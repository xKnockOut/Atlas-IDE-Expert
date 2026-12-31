/// <summary>Liest den Leckbericht eines Testlaufs (ATLAS_LEAK_TRACE=1) als Stapel mit Größe und Zahl der Blöcke
/// (#3840).</summary>
/// <remarks>
/// Liest den Leckbericht eines Testlaufs (ATLAS_LEAK_TRACE=1, TAllocationTrace.Report) für das Leck-Rückspiel
/// (#3840). Der Bericht ist Text: je Stapel eine Kopfzeile "96 Bytes in 2 Blöcken angelegt bei:" (bzw. "vergrößert
/// bei"), darunter eine Zeile je Rahmen, "Modul+$Offset" und, wenn die Map beim Test geladen war, dahinter
/// "Routine (Datei.pas:Zeile)". Rahmen ohne aufgelöste Stelle löst die Map-Datei aus --map auf. Alle anderen Zeilen
/// (Setup/Test/TearDown, Zähler der Aufzeichnung) und Stapel, die der Bericht nur zählt, bleiben unberührt; die
/// gezählten melden OmittedStacks.</remarks>
unit Atlas.Common.Leaks.ReportReader;

interface

uses
  Atlas.Text.MapFile,
  Atlas.Common.Leaks.Contract;

type
  TLeakReportReader = class
  public
    /// <summary>Stapel aus AText; AMap darf nil sein (dann bleiben unaufgelöste Rahmen unaufgelöst). AModule:
    /// Modul, zu dem AMap gehört, ohne Endung; Rahmen anderer Module bleiben unaufgelöst.</summary>
    class function Parse(const AText: string; const AMap: TMapFile; const AModule: string): TLeakReport; overload;
      static;
    /// <summary>Stapel aus AText ohne Map: Rahmen ohne Stelle bleiben unaufgelöst.</summary>
    class function Parse(const AText: string): TLeakReport; overload; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Text.Chars;

const
  cOffsetMark = '+$';
  cHeadingWords = 5;
  cOmittedMark = ' weitere Stapel mit '; // german-ok: Wortlaut des Berichts von TAllocationTrace
  cGrownWord = 'vergr';

/// <summary>Zerlegt AText an Leerzeichen, leere Teile entfallen.</summary>
function WordsOf(const AText: string): TArray<string>;
var
  mPart: string;
  mList: TList<string>;
begin
  mList := TList<string>.Create;
  try
    for mPart in AText.Split([' ']) do
    begin
      if mPart <> '' then
      begin
        mList.Add(mPart);
      end;
    end;
    Result := mList.ToArray;
  finally
    mList.Free;
  end;
end;

/// <summary>"96 Bytes in 2 Blöcken angelegt bei:" bzw. "… vergrößert bei (…):".</summary>
function TryHeading(const ALine: string; out AStack: TLeakStack): Boolean;
var
  mWords: TArray<string>;
  mBytes: Int64;
  mBlocks: Integer;
begin
  AStack := Default(TLeakStack);
  mWords := WordsOf(ALine);
  Result := (Length(mWords) >= cHeadingWords) and (mWords[1] = 'Bytes') and (mWords[2] = 'in') and
    TryStrToInt64(mWords[0], mBytes) and TryStrToInt(mWords[3], mBlocks);
  if Result then
  begin
    AStack.Bytes := mBytes;
    AStack.Blocks := mBlocks;
    AStack.Grown := ContainsText(ALine, cGrownWord);
  end;
end;

/// <summary>"… und 5 weitere Stapel mit 1234 Bytes (…)".</summary>
function TryOmitted(const ALine: string; out ACount: Integer; out ABytes: Int64): Boolean;
var
  mWords: TArray<string>;
  mIndex: Integer;
begin
  ACount := 0;
  ABytes := 0;
  Result := False;
  if not ContainsStr(ALine, cOmittedMark) then
  begin
    Exit;
  end;
  mWords := WordsOf(ALine);
  for mIndex := 0 to Length(mWords) - 6 do
  begin
    if (mWords[mIndex] = 'und') and (mWords[mIndex + 2] = 'weitere') and (mIndex + 5 < Length(mWords)) then
    begin
      Result := TryStrToInt(mWords[mIndex + 1], ACount) and TryStrToInt64(mWords[mIndex + 5], ABytes);
      Exit;
    end;
  end;
end;

/// <summary>"Routine (Datei.pas:123)" in Routine, Datei und Zeile; ohne Klammer ist alles Routine.</summary>
procedure ReadLocation(const AText: string; var AFrame: TLeakFrame);
var
  mOpen, mColon, mLine: Integer;
  mInside: string;
begin
  AFrame.Routine := AText;
  mOpen := LastDelimiter('(', AText);
  if (mOpen < 2) or not EndsStr(')', AText) then
  begin
    Exit;
  end;
  mInside := Copy(AText, mOpen + 1, Length(AText) - mOpen - 1);
  mColon := LastDelimiter(':', mInside);
  if (mColon < 2) or not TryStrToInt(Copy(mInside, mColon + 1, MaxInt), mLine) then
  begin
    Exit;
  end;
  AFrame.Routine := Trim(Copy(AText, 1, mOpen - 1));
  AFrame.FileName := Copy(mInside, 1, mColon - 1);
  AFrame.Line := mLine;
end;

/// <summary>"Modul+$1A2B3C Routine (Datei.pas:123)"; False, wenn die Zeile kein Rahmen ist.</summary>
function TryFrame(const ALine: string; out AFrame: TLeakFrame): Boolean;
var
  mText, mFirst: string;
  mSpace, mMark: Integer;
  mOffset: Int64;
begin
  AFrame := Default(TLeakFrame);
  mText := Trim(ALine);
  mSpace := Pos(' ', mText);
  if mSpace = 0 then
  begin
    mSpace := Length(mText) + 1;
  end;
  mFirst := Copy(mText, 1, mSpace - 1);
  mMark := Pos(cOffsetMark, mFirst);
  Result := (mMark > 1) and TryStrToInt64('$' + Copy(mFirst, mMark + Length(cOffsetMark), MaxInt), mOffset);
  if not Result then
  begin
    Exit;
  end;
  AFrame.Module := Copy(mFirst, 1, mMark - 1);
  AFrame.Offset := UInt64(mOffset);
  ReadLocation(Trim(Copy(mText, mSpace + 1, MaxInt)), AFrame);
end;

/// <summary>Ist AFrameModule ("Atlas.Tests.exe") das Modul AModule ("Atlas.Tests")? Packages tragen hinter dem Namen
/// oft noch die Versionsendung (Paket370.bpl), ihre Map nicht.</summary>
function IsModule(const AFrameModule, AModule: string): Boolean;
var
  mName: string;
begin
  mName := ChangeFileExt(AFrameModule, '');
  Result := (AModule <> '') and StartsText(AModule, mName) and
    ((Length(mName) = Length(AModule)) or TTextChars.IsDigits(Copy(mName, Length(AModule) + 1, MaxInt)));
end;

/// <summary>Löst einen Rahmen des Moduls AModule ohne Stelle über dessen Map auf.</summary>
procedure ResolveFrame(const AMap: TMapFile; const AModule: string; var AFrame: TLeakFrame);
var
  mLocation: TMapLocation;
begin
  if (AMap = nil) or (AFrame.FileName <> '') or (AFrame.Offset = 0) or
    not IsModule(AFrame.Module, AModule) then
  begin
    Exit;
  end;
  mLocation := AMap.Resolve(AFrame.Offset);
  if mLocation.Found then
  begin
    AFrame.Routine := mLocation.Routine;
    AFrame.FileName := mLocation.FileName;
    AFrame.Line := mLocation.Line;
  end;
end;

procedure CloseStack(AStacks: TList<TLeakStack>; var AStack: TLeakStack; var AFrames: TList<TLeakFrame>;
  var AOpen: Boolean);
begin
  if AOpen then
  begin
    AStack.Frames := AFrames.ToArray;
    AStacks.Add(AStack);
  end;
  AFrames.Clear;
  AOpen := False;
end;

{ TLeakReportReader }

class function TLeakReportReader.Parse(const AText: string): TLeakReport;
begin
  Result := Parse(AText, nil, '');
end;

class function TLeakReportReader.Parse(const AText: string; const AMap: TMapFile; const AModule: string):
  TLeakReport;
var
  mStacks: TList<TLeakStack>;
  mFrames: TList<TLeakFrame>;
  mStack: TLeakStack;
  mNext: TLeakStack;
  mFrame: TLeakFrame;
  mOpen: Boolean;
  mLine: string;
  mCount: Integer;
  mBytes: Int64;
begin
  Result := Default(TLeakReport);
  mStacks := TList<TLeakStack>.Create;
  mFrames := TList<TLeakFrame>.Create;
  try
    mStack := Default(TLeakStack);
    mOpen := False;
    for mLine in AText.Replace(#13, '').Split([#10]) do
    begin
      if TryHeading(mLine, mNext) then
      begin
        CloseStack(mStacks, mStack, mFrames, mOpen);
        mStack := mNext;
        mOpen := True;
      end
      else if TryOmitted(mLine, mCount, mBytes) then
      begin
        Inc(Result.OmittedStacks, mCount);
        Inc(Result.OmittedBytes, mBytes);
      end
      else if mOpen and TryFrame(mLine, mFrame) then
      begin
        ResolveFrame(AMap, AModule, mFrame);
        mFrames.Add(mFrame);
      end;
    end;
    CloseStack(mStacks, mStack, mFrames, mOpen);
    Result.Stacks := mStacks.ToArray;
  finally
    mFrames.Free;
    mStacks.Free;
  end;
end;

end.
