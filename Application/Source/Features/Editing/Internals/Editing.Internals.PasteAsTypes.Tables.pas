/// <summary>Einfügen als Delphi-Typen aus Tabellen: CSV, TSV und Markdown-Tabellen werden zu einer
/// Konstanten.</summary>
/// <remarks>
/// Einfügen als Delphi-Typen (#2558), Tabelle → Konstante: CSV (Komma oder Semikolon, Felder in "…" mit "" für ein
/// Anführungszeichen), TSV und Markdown-Tabellen. Die erste Zeile ist der Kopf und gibt die Feldnamen; der Typ einer
/// Spalte folgt aus ihren Werten (leere Zellen zählen nicht). Ergebnis: ein Record-Typ mit einem Feld je Spalte und
/// const cName: array[0..n-1] of TZeile = ((…), (…)); mit sauber gequoteten Texten.</remarks>
unit Editing.Internals.PasteAsTypes.Tables;

interface

uses
  Editing.Internals.PasteAsTypes.Code;

type
  /// <summary>Kopf und Zeilen einer Tabelle.</summary>
  TPasteAsTable = record
    Header: TArray<string>;
    Rows: TArray<TArray<string>>;
  end;

  TPasteAsTables = record
  public
    /// <summary>Liest AText als Markdown-Tabelle, TSV oder CSV; False, wenn es keine Tabelle mit Kopf, mindestens
    /// einer Zeile und überall gleich vielen (mindestens zwei) Spalten ist.</summary>
    class function Parse(const AText: string; out ATable: TPasteAsTable): Boolean; static;
    /// <summary>Record-Typ und Array-Konstante für ATable.</summary>
    class function Convert(const ATable: TPasteAsTable; const AOptions: TPasteAsOptions): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Names;

/// <summary>Nicht leere Zeilen von AText ohne Zeilenende.</summary>
function LinesOf(const AText: string): TArray<string>;
var
  mLine: string;
begin
  Result := nil;
  for mLine in StringReplace(AText, #13#10, #10, [rfReplaceAll]).Split([#10]) do
  begin
    if Trim(mLine) <> '' then
    begin
      Result := Result + [TrimRight(StringReplace(mLine, #13, '', [rfReplaceAll]))];
    end;
  end;
end;

/// <summary>Zellen einer Zeile mit Trennzeichen ADelimiter; "…" umschließt Zellen, "" ist ein Anführungszeichen.
/// </summary>
function SplitQuoted(const ALine: string; ADelimiter: Char): TArray<string>;
var
  mIndex: Integer;
  mCell: string;
  mQuoted: Boolean;
begin
  Result := nil;
  mCell := '';
  mQuoted := False;
  mIndex := 1;
  while mIndex <= Length(ALine) do
  begin
    if mQuoted and (ALine[mIndex] = '"') and (mIndex < Length(ALine)) and (ALine[mIndex + 1] = '"') then
    begin
      mCell := mCell + '"';
      Inc(mIndex);
    end
    else if ALine[mIndex] = '"' then
    begin
      mQuoted := not mQuoted;
    end
    else if (ALine[mIndex] = ADelimiter) and not mQuoted then
    begin
      Result := Result + [mCell];
      mCell := '';
    end
    else
    begin
      mCell := mCell + ALine[mIndex];
    end;
    Inc(mIndex);
  end;
  Result := Result + [mCell];
end;

/// <summary>Zellen einer Markdown-Zeile (| a | b |), \| als Zeichen.</summary>
function MarkdownCells(const ALine: string): TArray<string>;
var
  mLine: string;
  mCell: string;
begin
  mLine := Trim(ALine);
  if mLine.StartsWith('|') then
  begin
    mLine := Copy(mLine, 2, MaxInt);
  end;
  if mLine.EndsWith('|') and not mLine.EndsWith('\|') then
  begin
    mLine := Copy(mLine, 1, Length(mLine) - 1);
  end;
  Result := nil;
  for mCell in StringReplace(mLine, '\|', #1, [rfReplaceAll]).Split(['|']) do
  begin
    Result := Result + [Trim(StringReplace(mCell, #1, '|', [rfReplaceAll]))];
  end;
end;

/// <summary>Trennzeile einer Markdown-Tabelle (|---|:--:|)?</summary>
function IsSeparator(const ACells: TArray<string>): Boolean;
var
  mCell: string;
  mIndex: Integer;
begin
  Result := Length(ACells) > 0;
  for mCell in ACells do
  begin
    Result := Result and (Pos('-', mCell) > 0);
    for mIndex := 1 to Length(mCell) do
    begin
      Result := Result and CharInSet(mCell[mIndex], ['-', ':', ' ']);
    end;
  end;
end;

/// <summary>Alle Zeilen haben gleich viele Zellen, mindestens zwei?</summary>
function Rectangular(const ARows: TArray<TArray<string>>): Boolean;
var
  mRow: TArray<string>;
begin
  Result := (Length(ARows) >= 2) and (Length(ARows[0]) >= 2);
  for mRow in ARows do
  begin
    Result := Result and (Length(mRow) = Length(ARows[0]));
  end;
end;

/// <summary>Kopf und Zeilen aus ARows (erste Zeile Kopf).</summary>
function TableOf(const ARows: TArray<TArray<string>>): TPasteAsTable;
begin
  Result.Header := ARows[0];
  Result.Rows := Copy(ARows, 1, MaxInt);
end;

function ParseMarkdown(const ALines: TArray<string>; out ATable: TPasteAsTable): Boolean;
var
  mRows: TArray<TArray<string>>;
  mIndex: Integer;
begin
  Result := (Length(ALines) >= 3) and Trim(ALines[0]).StartsWith('|') and IsSeparator(MarkdownCells(ALines[1]));
  if not Result then
  begin
    Exit;
  end;
  mRows := [MarkdownCells(ALines[0])];
  for mIndex := 2 to High(ALines) do
  begin
    mRows := mRows + [MarkdownCells(ALines[mIndex])];
  end;
  Result := Rectangular(mRows);
  if Result then
  begin
    ATable := TableOf(mRows);
  end;
end;

function ParseDelimited(const ALines: TArray<string>; ADelimiter: Char; out ATable: TPasteAsTable): Boolean;
var
  mRows: TArray<TArray<string>>;
  mLine: string;
begin
  mRows := nil;
  for mLine in ALines do
  begin
    mRows := mRows + [SplitQuoted(mLine, ADelimiter)];
  end;
  Result := Rectangular(mRows);
  if Result then
  begin
    ATable := TableOf(mRows);
  end;
end;

{ TPasteAsTables }

class function TPasteAsTables.Parse(const AText: string; out ATable: TPasteAsTable): Boolean;
var
  mLines: TArray<string>;
begin
  ATable := Default(TPasteAsTable);
  mLines := LinesOf(AText);
  Result := ParseMarkdown(mLines, ATable) or ParseDelimited(mLines, #9, ATable) or
    ParseDelimited(mLines, ';', ATable) or ParseDelimited(mLines, ',', ATable);
end;

/// <summary>Art je Spalte aus allen Zeilen.</summary>
function ColumnScalars(const ATable: TPasteAsTable): TArray<TPasteAsScalar>;
var
  mColumn: Integer;
  mRow: TArray<string>;
begin
  Result := nil;
  SetLength(Result, Length(ATable.Header));
  for mColumn := 0 to High(Result) do
  begin
    Result[mColumn] := TPasteAsScalar.Unknown;
    for mRow in ATable.Rows do
    begin
      Result[mColumn] := TPasteAsCode.Merge(Result[mColumn], TPasteAsCode.ScalarOfText(mRow[mColumn]));
    end;
  end;
end;

/// <summary>Wert einer Zelle als Delphi-Ausdruck der Art AScalar; leere Zellen ergeben den Vorgabewert.</summary>
function ValueText(const ACell: string; AScalar: TPasteAsScalar): string;
var
  mCell: string;
begin
  mCell := Trim(ACell);
  if AScalar in [TPasteAsScalar.Int, TPasteAsScalar.Int64, TPasteAsScalar.Float] then
  begin
    Result := mCell;
    if Result = '' then
    begin
      Result := '0';
    end;
  end
  else if AScalar = TPasteAsScalar.Bool then
  begin
    Result := 'False';
    if SameText(mCell, 'true') then
    begin
      Result := 'True';
    end;
  end
  else
  begin
    Result := TPasteAsCode.Quoted(ACell);
  end;
end;

/// <summary>Feldnamen der Spalten, doppelte mit Nummer.</summary>
function FieldNames(const AHeader: TArray<string>): TArray<string>;
var
  mIndex, mOther, mNumber: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AHeader));
  for mIndex := 0 to High(AHeader) do
  begin
    Result[mIndex] := TPasteAsCode.FieldName(Trim(AHeader[mIndex]));
    mNumber := 1;
    for mOther := 0 to mIndex - 1 do
    begin
      if SameText(Result[mOther], Result[mIndex]) then
      begin
        Inc(mNumber);
      end;
    end;
    if mNumber > 1 then
    begin
      Result[mIndex] := Result[mIndex] + IntToStr(mNumber);
    end;
  end;
end;

class function TPasteAsTables.Convert(const ATable: TPasteAsTable; const AOptions: TPasteAsOptions): string;
var
  mTypeName, mBreak, mOne, mTwo, mRowText: string;
  mNames: TArray<string>;
  mScalars: TArray<TPasteAsScalar>;
  mColumn, mRow: Integer;
begin
  mBreak := AOptions.LineBreak;
  mOne := TPasteAsCode.Indent(AOptions, 1);
  mTwo := TPasteAsCode.Indent(AOptions, 2);
  mTypeName := TPasteAsCode.RootTypeName(AOptions.RootName);
  mNames := FieldNames(ATable.Header);
  mScalars := ColumnScalars(ATable);
  Result := '';
  if not AOptions.InTypeSection then
  begin
    Result := 'type' + mBreak;
  end;
  Result := Result + mOne + mTypeName + ' = record' + mBreak;
  for mColumn := 0 to High(mNames) do
  begin
    Result := Result + mTwo + mNames[mColumn] + ': ' + TPasteAsCode.TypeText(mScalars[mColumn]) + ';' + mBreak;
  end;
  Result := Result + mOne + 'end;' + mBreak + mBreak + 'const' + mBreak + mOne +
    AOptions.Prefixes.Constant(TTextNames.WithoutTypePrefix(mTypeName)) + ': array[0..' +
    IntToStr(High(ATable.Rows)) + '] of ' + mTypeName + ' = (' + mBreak;
  for mRow := 0 to High(ATable.Rows) do
  begin
    mRowText := '';
    for mColumn := 0 to High(mNames) do
    begin
      if mColumn > 0 then
      begin
        mRowText := mRowText + '; ';
      end;
      mRowText := mRowText + mNames[mColumn] + ': ' +
        ValueText(ATable.Rows[mRow][mColumn], mScalars[mColumn]);
    end;
    Result := Result + mTwo + '(' + mRowText + ')';
    if mRow < High(ATable.Rows) then
    begin
      Result := Result + ',' + mBreak;
    end;
  end;
  Result := Result + ');' + mBreak;
end;

end.
