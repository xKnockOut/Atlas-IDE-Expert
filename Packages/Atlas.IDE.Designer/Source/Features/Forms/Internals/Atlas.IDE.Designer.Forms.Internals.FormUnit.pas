/// <summary>Unit eines Formulars als Zeilen, ohne VCL und Windows: Felder und Handler im Text finden.</summary>
/// <remarks>
/// Für In Frame auslagern (#611) und Ereignis-Karte (#612). Erwartet die Form, die die IDE schreibt: Klasse
/// „TfrmKunden = class(TForm)“ bis „end;“, Methoden im Implementierungsteil
/// ab Spalte 1 mit „procedure TfrmKunden.X(“.</remarks>
unit Atlas.IDE.Designer.Forms.Internals.FormUnit;

interface

type
  /// <summary>Rumpf einer Methode der Formularklasse: Kopf bis letzte Zeile ohne Leerzeilen am Ende.</summary>
  TAtlasFormBody = record
    Name: string;
    First: Integer;
    Last: Integer;
  end;

  TAtlasFormUnit = record
    Lines: TArray<string>;
    /// <summary>Zeilen aus AText (CRLF oder LF).</summary>
    class function Create(const AText: string): TAtlasFormUnit; static;
    /// <summary>Zeilen mit CRLF verbunden.</summary>
    function Text: string;
    /// <summary>Zeile „implementation“; ohne sie Length(Lines).</summary>
    function ImplementationLine: Integer;
    /// <summary>Zeilen der Klassendeklaration AFormClass: von „= class“ bis „end;“, ohne Vorwärtsdeklaration
    /// „= class;“.</summary>
    function FindClass(const AFormClass: string; out AFirst, ALast: Integer): Boolean;
    /// <summary>Zeilen der Methode AFormClass.AName im Implementierungsteil ohne Leerzeilen am Ende.</summary>
    function FindBody(const AFormClass, AName: string; out AFirst, ALast: Integer): Boolean;
    /// <summary>Alle Methoden von AFormClass im Implementierungsteil in einem Durchlauf, Zeilen wie bei FindBody,
    /// in der Reihenfolge der Unit. Für viele Namen statt FindBody je Name (das läuft jedes Mal über die ganze
    /// Unit).</summary>
    function Bodies(const AFormClass: string): TArray<TAtlasFormBody>;
    /// <summary>Letzte Zeile des Kopfs oder der Deklaration, die in AFirst beginnt: die mit dem „;“ hinter der
    /// Parameterliste. Ohne Abschluss AFirst.</summary>
    function HeadEnd(AFirst: Integer): Integer;
    /// <summary>Feld „edtName: TEdit;“ bzw. Methode „procedure X(...);“: Name; sonst ''.</summary>
    class function MemberName(const ALine: string; out AIsMethod: Boolean): string; static;
    /// <summary>Beginnt hier etwas Neues auf oberster Ebene (Methode, Abschnitt, „{ TKlasse }“)?</summary>
    class function IsMethodHeader(const ALine: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Text.Lines,
  Atlas.Text.PascalScan;

const
  cCrLf = #13#10;

{ TAtlasFormUnit }

class function TAtlasFormUnit.Create(const AText: string): TAtlasFormUnit;
begin
  Result.Lines := AText.Replace(cCrLf, #10).Split([#10]);
end;

function TAtlasFormUnit.Text: string;
begin
  Result := string.Join(cCrLf, Lines);
end;

function TAtlasFormUnit.ImplementationLine: Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(Lines) do
  begin
    if SameText(Lines[mIndex].Trim, 'implementation') then
    begin
      Exit(mIndex);
    end;
  end;
  Result := Length(Lines);
end;

function TAtlasFormUnit.FindClass(const AFormClass: string; out AFirst, ALast: Integer): Boolean;
var
  mIndex: Integer;
begin
  AFirst := -1;
  ALast := -1;
  for mIndex := 0 to ImplementationLine - 1 do
  begin
    if (AFirst < 0) and StartsText(AFormClass + ' = class', Lines[mIndex].Trim) and
      not StartsText(AFormClass + ' = class;', Lines[mIndex].Trim) then
    begin
      AFirst := mIndex;
    end
    else if (AFirst >= 0) and SameText(Lines[mIndex].Trim, 'end;') then
    begin
      ALast := mIndex;
      Break;
    end;
  end;
  Result := (AFirst >= 0) and (ALast > AFirst);
end;

function TAtlasFormUnit.FindBody(const AFormClass, AName: string; out AFirst, ALast: Integer): Boolean;
var
  mIndex: Integer;
  mHead: string;
begin
  AFirst := -1;
  ALast := -1;
  mHead := 'procedure ' + AFormClass + '.' + AName;
  for mIndex := ImplementationLine to High(Lines) do
  begin
    if AFirst < 0 then
    begin
      if StartsText(mHead + '(', Lines[mIndex].Trim) or SameText(mHead + ';', Lines[mIndex].Trim) then
      begin
        AFirst := mIndex;
      end;
    end
    else if IsMethodHeader(Lines[mIndex]) then
    begin
      Break;
    end
    else
    begin
      ALast := mIndex;
    end;
  end;
  // Leerzeilen am Ende gehören nicht zur Methode.
  while (ALast > AFirst) and (Lines[ALast].Trim = '') do
  begin
    Dec(ALast);
  end;
  Result := (AFirst >= 0) and (ALast > AFirst);
end;

/// <summary>Name der Methode, wenn ATrimmed ihr Kopf ist: APrefix, dann Name und „(“, oder APrefix, Name und „;“
/// als ganze Zeile.</summary>
function HeadName(const ATrimmed, APrefix: string; out AName: string): Boolean;
var
  mRest: string;
  mEnd: Integer;
begin
  AName := '';
  Result := False;
  if not StartsText(APrefix, ATrimmed) then
  begin
    Exit;
  end;
  mRest := Copy(ATrimmed, Length(APrefix) + 1, MaxInt);
  mEnd := Pos('(', mRest);
  if mEnd = 0 then
  begin
    // Ohne Parameter nur „Name;“ als ganze Zeile.
    mEnd := Length(mRest);
    if (mEnd = 0) or (mRest[mEnd] <> ';') then
    begin
      Exit;
    end;
  end;
  AName := Copy(mRest, 1, mEnd - 1);
  Result := AName <> '';
end;

function TAtlasFormUnit.Bodies(const AFormClass: string): TArray<TAtlasFormBody>;
var
  mList: TList<TAtlasFormBody>;
  mBody: TAtlasFormBody;
  mOpen: Boolean;
  mIndex: Integer;
  mPrefix, mName: string;

  procedure CloseBody;
  begin
    // Leerzeilen am Ende gehören nicht zur Methode.
    while (mBody.Last > mBody.First) and (Lines[mBody.Last].Trim = '') do
    begin
      Dec(mBody.Last);
    end;
    if mBody.Last > mBody.First then
    begin
      mList.Add(mBody);
    end;
    mOpen := False;
  end;

begin
  mPrefix := 'procedure ' + AFormClass + '.';
  mOpen := False;
  mBody := Default(TAtlasFormBody);
  mList := TList<TAtlasFormBody>.Create;
  try
    for mIndex := ImplementationLine to High(Lines) do
    begin
      if HeadName(Lines[mIndex].Trim, mPrefix, mName) then
      begin
        if mOpen then
        begin
          CloseBody;
        end;
        mBody.Name := mName;
        mBody.First := mIndex;
        mBody.Last := -1;
        mOpen := True;
      end
      else if mOpen and IsMethodHeader(Lines[mIndex]) then
      begin
        CloseBody;
      end
      else if mOpen then
      begin
        mBody.Last := mIndex;
      end;
    end;
    if mOpen then
    begin
      CloseBody;
    end;
    Result := mList.ToArray;
  finally
    mList.Free;
  end;
end;

/// <summary>Steht in ALine ein „;“ außerhalb von Klammern? ADepth ist die Klammertiefe davor bzw. danach.</summary>
function EndsHead(const ALine: string; var ADepth: Integer): Boolean;
var
  mIndex, mNext: Integer;
begin
  mIndex := 1;
  while mIndex <= Length(ALine) do
  begin
    mNext := TPascalScan.SkipNoise(ALine, mIndex);
    if mNext > mIndex then
    begin
      mIndex := mNext;
      Continue;
    end;
    case ALine[mIndex] of
      '(', '[':
        Inc(ADepth);
      ')', ']':
        Dec(ADepth);
      ';':
        if ADepth <= 0 then
        begin
          Exit(True);
        end;
    end;
    Inc(mIndex);
  end;
  Result := False;
end;

function TAtlasFormUnit.HeadEnd(AFirst: Integer): Integer;
var
  mIndex, mDepth: Integer;
begin
  mDepth := 0;
  for mIndex := AFirst to High(Lines) do
  begin
    if EndsHead(Lines[mIndex], mDepth) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := AFirst;
end;

class function TAtlasFormUnit.MemberName(const ALine: string; out AIsMethod: Boolean): string;
var
  mText: string;
begin
  mText := ALine.Trim;
  AIsMethod := StartsText('procedure ', mText);
  if AIsMethod then
  begin
    mText := Copy(mText, Length('procedure ') + 1, MaxInt);
    Result := Copy(mText, 1, Pos('(', mText + '(') - 1).Replace(';', '').Trim;
  end
  else if (Pos(':', mText) > 0) and EndsText(';', mText) then
  begin
    Result := Copy(mText, 1, Pos(':', mText) - 1).Trim;
  end
  else
  begin
    Result := '';
  end;
end;

class function TAtlasFormUnit.IsMethodHeader(const ALine: string): Boolean;
var
  mText: string;
begin
  mText := ALine.TrimLeft;
  Result := (TTextLines.IndentOf(ALine) = '') and (StartsText('procedure ', mText) or StartsText('function ', mText) or
    StartsText('constructor ', mText) or StartsText('destructor ', mText) or StartsText('class ', mText) or
    SameText(mText.Trim, 'initialization') or SameText(mText.Trim, 'finalization') or SameText(mText.Trim, 'end.') or
    StartsText('{ T', mText));
end;

end.
