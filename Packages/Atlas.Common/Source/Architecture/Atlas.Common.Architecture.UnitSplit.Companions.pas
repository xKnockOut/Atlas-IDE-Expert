/// <summary>Führt beim Aufteilen einer Unit (#3851) Begleitdateien wie Projektdateien und Listen für die neuen Units
/// nach.</summary>
/// <remarks>
/// Unit aufteilen (#3851): Begleitdateien der Ausgangsunit. Andere Projektdateien (.dpr, .dpk, .dproj von
/// Testprojekten und Servern) und Listen (.txt, .tsv) führen die Ausgangsunit zeilenweise. Für jede neue Unit
/// bildet der Schreiber die Zeile nach: gleiche Form, Name ersetzt (alle Vorkommen der Zeile, auch im Dateipfad).
///
/// - Projektdatei: Zeile mit der Unit als ganzem Wort, die ein Eintrag ist (DCCReference, "Name in 'Pfad'" oder
///   Zeile, die mit dem Namen beginnt). Endet die Zeile mit ";" (letzter Eintrag der uses-Liste), wird das Zeichen
///   in der Vorlage zu "," und die letzte Kopie behält das ";".
/// - Liste: nur Zeilen, die genau den Namen enthalten (getrimmt).
/// - Ganzes Wort: kein Buchstabe, keine Ziffer, kein "_" oder "." davor und kein Buchstabe, keine Ziffer, kein "_"
///   dahinter; ein Punkt dahinter gehört nur zur Unit, wenn ein weiterer Namensteil folgt, der nicht "pas" ist
///   (Probe.Tests ist eine andere Unit als Probe, Probe.pas ist die Datei von Probe).
/// - Steht schon eine der neuen Units in der Datei, ändert der Schreiber sie nicht (wiederholtes Anwenden).
/// - Zeilenenden der Datei bleiben erhalten. Dateien anderer Art (Doku, JSON) bekommen keine Änderung; wie oft sie
///   die Unit nennen, zählt Mentions für einen Hinweis.</remarks>
unit Atlas.Common.Architecture.UnitSplit.Companions;

interface

uses
  Atlas.Common.Documents.Contract;

type
  TUnitSplitCompanions = class
  public
    /// <summary>Kann der Schreiber die Datei nach Name und Endung ändern (.dpr, .dpk, .dproj, .txt, .tsv)?</summary>
    class function IsEditable(const AFileName: string): Boolean; static;
    /// <summary>Edits für den Text AText der Datei AFileName: hinter jeder Zeile der Unit AUnitName die Zeilen der
    /// neuen Units ANewUnits. False ohne Änderung (keine Zeile, oder eine neue Unit steht schon in der Datei).</summary>
    class function Edits(const AFileName, AText, AUnitName: string; const ANewUnits: TArray<string>;
      out AEdits: TArray<TTextEdit>): Boolean; static;
    /// <summary>Wie oft steht AUnitName als ganzes Wort in AText?</summary>
    class function Mentions(const AText, AUnitName: string): Integer; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Text.Chars,
  Atlas.Text.Lines;

function IsNameChar(AChar: Char): Boolean;
begin
  Result := TTextChars.IsIdentChar(AChar);
end;

/// <summary>Steht an AStart (1-basiert) ein ganzes Wort AName (siehe Kopf)?</summary>
function IsWordAt(const AText, AName: string; AStart: Integer): Boolean;
var
  mAfter, mEnd: Integer;
begin
  Result := False;
  if (AStart > 1) and (IsNameChar(AText[AStart - 1]) or (AText[AStart - 1] = '.')) then
  begin
    Exit;
  end;
  mAfter := AStart + Length(AName);
  if mAfter > Length(AText) then
  begin
    Exit(True);
  end;
  if IsNameChar(AText[mAfter]) then
  begin
    Exit;
  end;
  if (AText[mAfter] = '.') and (mAfter < Length(AText)) and IsNameChar(AText[mAfter + 1]) then
  begin
    mEnd := mAfter + 1;
    while (mEnd <= Length(AText)) and IsNameChar(AText[mEnd]) do
    begin
      Inc(mEnd);
    end;
    Exit(SameText(Copy(AText, mAfter + 1, mEnd - mAfter - 1), 'pas'));
  end;
  Result := True;
end;

/// <summary>Nächstes ganzes Wort AName ab AFrom (1-basiert); 0 ohne.</summary>
function FindWord(const AText, AName: string; AFrom: Integer): Integer;
var
  mText, mName: string;
begin
  mText := LowerCase(AText);
  mName := LowerCase(AName);
  Result := PosEx(mName, mText, AFrom);
  while Result > 0 do
  begin
    if IsWordAt(AText, AName, Result) then
    begin
      Exit;
    end;
    Result := PosEx(mName, mText, Result + 1);
  end;
end;

function ReplaceWord(const AText, AName, ANewName: string): string;
var
  mFrom, mAt: Integer;
begin
  Result := '';
  mFrom := 1;
  mAt := FindWord(AText, AName, mFrom);
  while mAt > 0 do
  begin
    Result := Result + Copy(AText, mFrom, mAt - mFrom) + ANewName;
    mFrom := mAt + Length(AName);
    mAt := FindWord(AText, AName, mFrom);
  end;
  Result := Result + Copy(AText, mFrom, MaxInt);
end;

function IsProjectFile(const AFileName: string): Boolean;
begin
  Result := MatchText(ExtractFileExt(AFileName), ['.dpr', '.dpk', '.dproj']);
end;

/// <summary>Ist die Zeile ein Eintrag der Unit (siehe Kopf)?</summary>
function IsEntry(const AFileName, ALine, AUnitName: string): Boolean;
var
  mTrimmed: string;
begin
  mTrimmed := Trim(ALine);
  if IsProjectFile(AFileName) then
  begin
    Result := (FindWord(ALine, AUnitName, 1) > 0) and
      (ContainsText(ALine, 'DCCReference') or ContainsText(ALine, ' in ''') or (FindWord(mTrimmed, AUnitName, 1) = 1));
  end
  else
  begin
    Result := SameText(mTrimmed, AUnitName);
  end;
end;

/// <summary>Kopie der Zeile für AName; endet die Vorlage mit ";" (ASemicolon), wird es außer beim letzten
/// Namen (ALast) zu ",".</summary>
function CopyOf(const ALine, AUnitName, AName: string; ASemicolon, ALast: Boolean): string;
var
  mTrimmed: string;
begin
  Result := ReplaceWord(ALine, AUnitName, AName);
  if ASemicolon and not ALast then
  begin
    mTrimmed := Result.TrimRight;
    Result := Copy(mTrimmed, 1, Length(mTrimmed) - 1) + ',';
  end;
end;

{ TUnitSplitCompanions }

class function TUnitSplitCompanions.IsEditable(const AFileName: string): Boolean;
begin
  Result := IsProjectFile(AFileName) or MatchText(ExtractFileExt(AFileName), ['.txt', '.tsv']);
end;

class function TUnitSplitCompanions.Mentions(const AText, AUnitName: string): Integer;
var
  mAt: Integer;
begin
  Result := 0;
  mAt := FindWord(AText, AUnitName, 1);
  while mAt > 0 do
  begin
    Inc(Result);
    mAt := FindWord(AText, AUnitName, mAt + Length(AUnitName));
  end;
end;

/// <summary>Edit, der hinter der Zeile ALine (Nummer ALineNo) die Kopien für ANewUnits einfügt.</summary>
function LineEdit(const ALine: string; ALineNo: Integer; const AUnitName, ABreak: string;
  const ANewUnits: TArray<string>): TTextEdit;
var
  mCopies: string;
  mIndex, mKept: Integer;
  mSemicolon: Boolean;
begin
  mSemicolon := ALine.TrimRight.EndsWith(';');
  mCopies := '';
  for mIndex := 0 to High(ANewUnits) do
  begin
    mCopies := mCopies + ABreak + CopyOf(ALine, AUnitName, ANewUnits[mIndex], mSemicolon, mIndex = High(ANewUnits));
  end;
  if mSemicolon then
  begin
    // Die Vorlage gibt das ";" an die letzte Kopie ab und endet selbst auf ",".
    mKept := Length(ALine.TrimRight);
    Result := TTextEdit.Create(TTextRange.Create(ALineNo, mKept - 1, ALineNo, mKept), ',' + mCopies);
  end
  else
  begin
    Result := TTextEdit.Create(TTextRange.Create(ALineNo, Length(ALine), ALineNo, Length(ALine)), mCopies);
  end;
end;

class function TUnitSplitCompanions.Edits(const AFileName, AText, AUnitName: string;
  const ANewUnits: TArray<string>; out AEdits: TArray<TTextEdit>): Boolean;
var
  mBreak, mLine, mNew: string;
  mStart, mEnd, mLineNo, mLength: Integer;
begin
  AEdits := nil;
  Result := False;
  if not IsEditable(AFileName) or (Length(ANewUnits) = 0) then
  begin
    Exit;
  end;
  for mNew in ANewUnits do
  begin
    if Mentions(AText, mNew) > 0 then
    begin
      Exit;
    end;
  end;
  mBreak := TTextLines.LineBreakOf(AText);
  mStart := 1;
  mLineNo := 0;
  while mStart <= Length(AText) do
  begin
    mEnd := PosEx(#10, AText, mStart);
    if mEnd = 0 then
    begin
      mEnd := Length(AText) + 1;
    end;
    mLength := mEnd - mStart;
    if (mLength > 0) and (AText[mStart + mLength - 1] = #13) then
    begin
      Dec(mLength);
    end;
    mLine := Copy(AText, mStart, mLength);
    if IsEntry(AFileName, mLine, AUnitName) then
    begin
      AEdits := AEdits + [LineEdit(mLine, mLineNo, AUnitName, mBreak, ANewUnits)];
    end;
    Inc(mLineNo);
    mStart := mEnd + 1;
  end;
  Result := Length(AEdits) > 0;
end;

end.
