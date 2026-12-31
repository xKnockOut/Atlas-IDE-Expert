/// <summary>Findet Units, die nur in inaktiven {$IFDEF}-Zweigen einer uses-Liste stehen (#2993), für die
/// Index-Lücken.</summary>
/// <remarks>
/// Units, die nur in einem inaktiven {$IFDEF}-Zweig einer uses-Liste stehen (#2993). Der Extraktor liest den Text
/// ohne die inaktiven Zweige; eine Unit wie Winapi.Windows hinter {$IFDEF MSWINDOWS} fehlt deshalb in
/// InterfaceUses und ImplementationUses, und der Index erfährt nie von ihr. get_index_coverage zeigt sie trotzdem als
/// Lücke („unter Linux inaktiv“), damit klar ist, warum eine Regel dort weniger prüft.
///
/// Gelesen wird der ganze Text ohne Vorverarbeitung: Kommentare, Direktiven ({$…}) und Zeichenketten überspringt
/// die Suche, alles zwischen dem Wort uses und dem Semikolon zählt als Liste. Von dieser Menge gehen die Units ab,
/// die der Extraktor schon aus dem aktiven Text kennt.</remarks>
unit Atlas.Common.Index.Internals.Extractor.InactiveUses;

interface

type
  TIndexInactiveUses = class
  public
    /// <summary>Units aus allen uses-Listen von AText, die nicht in AActive stehen, ohne Wiederholung in der
    /// Reihenfolge ihres Auftretens (Großschreibung wie im Text).</summary>
    class function Collect(const AText: string; const AActive: TArray<string>): TArray<string>; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Text.Chars;

type
  /// <summary>Liest die uses-Listen eines Textes in einem Durchgang.</summary>
  TUsesScanner = class
  private
    FText: string;
    FPos: Integer;
    FInUses: Boolean;
    FExpectName: Boolean;
    FNames: TList<string>;
    function Peek(AOffset: Integer): Char;
    procedure SkipBraces;
    procedure SkipParenComment;
    procedure SkipLineComment;
    procedure SkipString;
    function ReadName: string;
    procedure OnName(const AName: string);
  public
    constructor Create(const AText: string);
    destructor Destroy; override;
    function Run: TArray<string>;
  end;

/// <summary>Anfang eines Namens in uses: Bezeichner oder &amp; (maskierter Bezeichner).</summary>
function IsNameStart(AChar: Char): Boolean;
begin
  Result := (AChar = '&') or TTextChars.IsIdentStart(AChar);
end;

function IsNamePart(AChar: Char): Boolean;
begin
  Result := TTextChars.IsIdentChar(AChar);
end;

{ TUsesScanner }

constructor TUsesScanner.Create(const AText: string);
begin
  inherited Create;
  FText := AText;
  FPos := 1;
  FNames := TList<string>.Create;
end;

destructor TUsesScanner.Destroy;
begin
  FNames.Free;
  inherited;
end;

function TUsesScanner.Peek(AOffset: Integer): Char;
begin
  Result := TTextChars.CharAt(FText, FPos + AOffset);
end;

procedure TUsesScanner.SkipBraces;
begin
  while (FPos <= Length(FText)) and (FText[FPos] <> '}') do
  begin
    Inc(FPos);
  end;
  Inc(FPos);
end;

procedure TUsesScanner.SkipParenComment;
begin
  Inc(FPos, 2);
  while (FPos <= Length(FText)) and not ((FText[FPos] = '*') and (Peek(1) = ')')) do
  begin
    Inc(FPos);
  end;
  Inc(FPos, 2);
end;

procedure TUsesScanner.SkipLineComment;
begin
  while (FPos <= Length(FText)) and not CharInSet(FText[FPos], [#10, #13]) do
  begin
    Inc(FPos);
  end;
end;

procedure TUsesScanner.SkipString;
begin
  Inc(FPos);
  while FPos <= Length(FText) do
  begin
    if FText[FPos] = '''' then
    begin
      // Zwei Hochkommas hintereinander sind ein Hochkomma im Text.
      if Peek(1) = '''' then
      begin
        Inc(FPos, 2);
      end
      else
      begin
        Inc(FPos);
        Exit;
      end;
    end
    else
    begin
      Inc(FPos);
    end;
  end;
end;

function TUsesScanner.ReadName: string;
var
  mStart: Integer;
begin
  mStart := FPos;
  // Das & gehört zum Namen, ist aber selbst kein Namenszeichen: ohne diesen Schritt bliebe die Schleife an einem
  // einzelnen & (Operator, maskierter Bezeichner) ohne Fortschritt stehen.
  if Peek(0) = '&' then
  begin
    Inc(FPos);
  end;
  while IsNamePart(Peek(0)) or ((Peek(0) = '.') and IsNameStart(Peek(1))) do
  begin
    Inc(FPos);
  end;
  Result := Copy(FText, mStart, FPos - mStart);
end;

procedure TUsesScanner.OnName(const AName: string);
begin
  if not FInUses then
  begin
    if SameText(AName, 'uses') then
    begin
      FInUses := True;
      FExpectName := True;
    end;
    Exit;
  end;
  if FExpectName then
  begin
    FExpectName := False;
    FNames.Add(AName);
  end;
end;

function TUsesScanner.Run: TArray<string>;
var
  mChar: Char;
begin
  while FPos <= Length(FText) do
  begin
    mChar := FText[FPos];
    if mChar = '{' then
    begin
      SkipBraces;
    end
    else if (mChar = '(') and (Peek(1) = '*') then
    begin
      SkipParenComment;
    end
    else if (mChar = '/') and (Peek(1) = '/') then
    begin
      SkipLineComment;
    end
    else if mChar = '''' then
    begin
      SkipString;
    end
    else if IsNameStart(mChar) then
    begin
      OnName(ReadName);
    end
    else
    begin
      if FInUses and (mChar = ',') then
      begin
        FExpectName := True;
      end
      else if mChar = ';' then
      begin
        FInUses := False;
        FExpectName := False;
      end;
      Inc(FPos);
    end;
  end;
  Result := FNames.ToArray;
end;

{ TIndexInactiveUses }

class function TIndexInactiveUses.Collect(const AText: string; const AActive: TArray<string>): TArray<string>;
var
  mScanner: TUsesScanner;
  mName: string;
  mFound: TList<string>;
  mKnown: TDictionary<string, Boolean>;
begin
  Result := nil;
  mScanner := TUsesScanner.Create(AText);
  mFound := TList<string>.Create;
  mKnown := TDictionary<string, Boolean>.Create;
  try
    for mName in AActive do
    begin
      mKnown.AddOrSetValue(UpperCase(mName), True);
    end;
    for mName in mScanner.Run do
    begin
      if not mKnown.ContainsKey(UpperCase(mName)) then
      begin
        mKnown.Add(UpperCase(mName), True);
        mFound.Add(mName);
      end;
    end;
    Result := mFound.ToArray;
  finally
    mKnown.Free;
    mFound.Free;
    mScanner.Free;
  end;
end;

end.
