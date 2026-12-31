/// <summary>CSV-Export des Fensters „Atlas Components“ ohne VCL: die gezeigten Zeilen mit Kopfzeile,
/// Excel-tauglich.</summary>
/// <remarks>
/// CSV-Export des Fensters „Atlas Components“ (#3886) ohne VCL: die gezeigten Zeilen in der Reihenfolge der Liste mit
/// Kopfzeile. Spalten Herkunft (Gruppe), Name, Version, Lizenz, Lieferant und Genutzt von; Ordner bzw. Datei, PURL und
/// fehlende Angaben nur, wenn eine der Zeilen sie hat. Excel-tauglich: Zeilenende CRLF, Bytes als UTF-8 mit BOM, Felder
/// maskiert wie TTextCsv (Atlas.Text.Csv). Der Trenner kommt vom Aufrufer (Einstellung build.componentsCsvSeparator
/// bzw. Listentrennzeichen des Systems).</remarks>
unit Atlas.IDE.Build.Components.Hosting.Csv;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.Components.Contract;

type
  TAtlasComponentsCsv = class
  public const
    /// <summary>Endung des vorgeschlagenen Dateinamens: „Kasse-komponenten.csv“.</summary>
    cFileSuffix = '-komponenten.csv';
    cFileBase = 'komponenten.csv';
    cExtension = 'csv';
  public
    /// <summary>CSV-Text der Zeilen ARows (in dieser Reihenfolge) mit Kopfzeile; jede Zeile endet mit CRLF.</summary>
    class function Text(const ARows: TAtlasComponentRows; ASeparator: Char): string; static;
    /// <summary>AText als UTF-8 mit BOM (Excel erkennt so die Kodierung).</summary>
    class function Bytes(const AText: string): TBytes; static;
    /// <summary>Trenner aus der Einstellung ASetting (build.componentsCsvSeparator); leer = Listentrennzeichen des
    /// Systems (FormatSettings.ListSeparator).</summary>
    class function Separator(const ASetting: string): Char; static;
    /// <summary>Vorschlag für den Dateinamen nach der Projektdatei AProject: „Kasse-komponenten.csv“; ohne Projekt
    /// „komponenten.csv“.</summary>
    class function FileName(const AProject: string): string; static;
  end;

implementation

uses
  Atlas.Text.Csv,
  Atlas.IDE.Build.Components.Hosting.Format,
  Atlas.IDE.Build.Components.Hosting.Texts;

const
  cLineBreak = #13#10;
  cListSeparator = ', ';

type
  /// <summary>Welche der Spalten, die nur bei vorhandenen Angaben erscheinen, die Datei hat.</summary>
  TOptionalColumns = record
    Place: Boolean;
    Purl: Boolean;
    Missing: Boolean;
  end;

/// <summary>Ordner der Bibliothek, sonst die Datei (Laufzeit- bzw. Projektdatei).</summary>
function PlaceOf(const ARow: TAtlasComponentRow): string;
begin
  Result := ARow.Folder;
  if Result = '' then
  begin
    Result := ARow.FileName;
  end;
end;

/// <summary>Was fehlt, mit den Spaltennamen: „Version, Lizenz“.</summary>
function MissingOf(const ARow: TAtlasComponentRow): string;
begin
  Result := '';
  if ARow.MissingVersion then
  begin
    Result := TAtlasComponentsStrings.Text(TAtlasComponentsTextId.ColVersion);
  end;
  if ARow.MissingLicense then
  begin
    if Result <> '' then
    begin
      Result := Result + cListSeparator;
    end;
    Result := Result + TAtlasComponentsStrings.Text(TAtlasComponentsTextId.ColLicense);
  end;
end;

function OptionalColumnsOf(const ARows: TAtlasComponentRows): TOptionalColumns;
var
  mRow: TAtlasComponentRow;
begin
  Result := Default(TOptionalColumns);
  for mRow in ARows do
  begin
    Result.Place := Result.Place or (PlaceOf(mRow) <> '');
    Result.Purl := Result.Purl or (mRow.Purl <> '');
    Result.Missing := Result.Missing or mRow.MissingVersion or mRow.MissingLicense;
  end;
end;

/// <summary>AValue an ACells anhängen, wenn AShow.</summary>
procedure AddIf(var ACells: TArray<string>; AShow: Boolean; const AValue: string);
var
  mCount: Integer;
begin
  if AShow then
  begin
    mCount := Length(ACells);
    SetLength(ACells, mCount + 1);
    ACells[mCount] := AValue;
  end;
end;

function HeaderCells(const AColumns: TOptionalColumns): TArray<string>;
begin
  Result := TArray<string>.Create(TAtlasComponentsStrings.Text(TAtlasComponentsTextId.CsvOrigin),
    TAtlasComponentsStrings.Text(TAtlasComponentsTextId.ColName),
    TAtlasComponentsStrings.Text(TAtlasComponentsTextId.ColVersion),
    TAtlasComponentsStrings.Text(TAtlasComponentsTextId.ColLicense),
    TAtlasComponentsStrings.Text(TAtlasComponentsTextId.ColSupplier),
    TAtlasComponentsStrings.Text(TAtlasComponentsTextId.ColUsedBy));
  AddIf(Result, AColumns.Place, TAtlasComponentsStrings.Text(TAtlasComponentsTextId.CsvPlace));
  AddIf(Result, AColumns.Purl, TAtlasComponentsStrings.Text(TAtlasComponentsTextId.CsvPurl));
  AddIf(Result, AColumns.Missing, TAtlasComponentsStrings.Text(TAtlasComponentsTextId.CsvMissing));
end;

function RowCells(const ARow: TAtlasComponentRow; const AColumns: TOptionalColumns): TArray<string>;
begin
  Result := TArray<string>.Create(TAtlasComponentsFormat.OriginCaption(ARow.Origin), ARow.Name, ARow.Version,
    ARow.License, ARow.Supplier, TAtlasComponentsFormat.UsedByCell(ARow));
  AddIf(Result, AColumns.Place, PlaceOf(ARow));
  AddIf(Result, AColumns.Purl, ARow.Purl);
  AddIf(Result, AColumns.Missing, MissingOf(ARow));
end;

{ TAtlasComponentsCsv }

class function TAtlasComponentsCsv.Text(const ARows: TAtlasComponentRows; ASeparator: Char): string;
var
  mColumns: TOptionalColumns;
  mBuilder: TStringBuilder;
  mRow: TAtlasComponentRow;
begin
  mColumns := OptionalColumnsOf(ARows);
  mBuilder := TStringBuilder.Create;
  try
    mBuilder.Append(TTextCsv.Row(HeaderCells(mColumns), ASeparator)).Append(cLineBreak);
    for mRow in ARows do
    begin
      mBuilder.Append(TTextCsv.Row(RowCells(mRow, mColumns), ASeparator)).Append(cLineBreak);
    end;
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

class function TAtlasComponentsCsv.Bytes(const AText: string): TBytes;
begin
  Result := TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes(AText);
end;

class function TAtlasComponentsCsv.Separator(const ASetting: string): Char;
begin
  Result := TTextCsv.Separator(ASetting, FormatSettings.ListSeparator);
end;

class function TAtlasComponentsCsv.FileName(const AProject: string): string;
var
  mName: string;
begin
  // Beide Trenner: Pfade kommen aus der IDE mit \, aus Einstellungen auch mit /.
  mName := StringReplace(StringReplace(AProject, '\', PathDelim, [rfReplaceAll]), '/', PathDelim, [rfReplaceAll]);
  mName := ChangeFileExt(ExtractFileName(mName), '');
  Result := cFileBase;
  if mName <> '' then
  begin
    Result := mName + cFileSuffix;
  end;
end;

end.
