unit Atlas.Tests.Scip;

// Kleines Projekt im Speicher für die Tests des SCIP-Exports (#3959): Units, Bibliotheks-Units und Include-Dateien
// unter cRoot, dazu Dokumente und Symbolnamen an markierten Stellen. TScipTestFile liest eine geschriebene SCIP-Datei
// und prüft, was scip.proto verlangt.

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Scip.Contract,
  Atlas.Common.Scip.Export;

type
  TScipTestProject = class
  public const
    /// <summary>Wurzel des Projekts.</summary>
    cRoot = 'C:\P\';
    /// <summary>Ordner der Bibliotheks-Units außerhalb der Wurzel.</summary>
    cLibrary = 'C:\Lib\';
    /// <summary>Anfang jedes globalen Symbolnamens.</summary>
    cPrefix = 'atlas delphi . . ';
  private
    /// <summary>Texte nach Dateiname in Großbuchstaben.</summary>
    FTexts: TDictionary<string, string>;
    FFiles: TArray<string>;
    FIndex: ISymbolIndex;
    FResolver: TNameResolver;
    FExport: TScipExport;
    function ReadText(const AFileName: string; out AText: string): Boolean;
    /// <summary>Include-Datei AName neben der Hauptdatei bzw. mit ganzem Pfad.</summary>
    function ReadInclude(const AName, AFromFile: string; out AFileName, AText: string): Boolean;
    /// <summary>Vorkommen in AUnitName, das am AOccurrence-ten AMarker beginnt; leer ohne.</summary>
    function OccurrenceAt(const AUnitName, AMarker: string; AOccurrence: Integer): TScipOccurrence;
  public
    constructor Create;
    destructor Destroy; override;
    /// <summary>Nimmt die Projekt-Unit AUnitName mit dem Text AText auf.</summary>
    procedure AddUnit(const AUnitName, AText: string);
    /// <summary>Nimmt die Bibliotheks-Unit AUnitName mit dem Text AText auf (kein Dokument).</summary>
    procedure AddLibrary(const AUnitName, AText: string);
    /// <summary>Text einer Include-Datei; vor den Units aufnehmen, die sie einbinden.</summary>
    procedure AddInclude(const AFileName, AText: string);
    /// <summary>Export über alle Projekt-Units; entsteht beim ersten Zugriff.</summary>
    function Export_: TScipExport;
    /// <summary>Dokument der Projekt-Unit AUnitName.</summary>
    function Document(const AUnitName: string): TScipDocument;
    /// <summary>Symbolname ohne cPrefix an der Stelle AMarker in AUnitName, davor "D " bei einer Definition und
    /// "I " bei einem uses-Eintrag; '' ohne Vorkommen.</summary>
    function SymbolAt(const AUnitName, AMarker: string; AOccurrence: Integer): string; overload;
    /// <summary>Wie oben beim ersten Vorkommen von AMarker.</summary>
    function SymbolAt(const AUnitName, AMarker: string): string; overload;
    /// <summary>Quelltext unter dem Vorkommen an AMarker in AUnitName; '' ohne Vorkommen.</summary>
    function TextAt(const AUnitName, AMarker: string): string;
    /// <summary>Symbolinformation zu ASymbol (ohne cPrefix) im Dokument AUnitName; genau eine.</summary>
    function Information(const AUnitName, ASymbol: string): TScipSymbolInformation;
    /// <summary>Beziehungen von ASymbol (ohne cPrefix) in Reihenfolge, getrennt durch |: "RI Unit/TFoo#Bar()."
    /// mit R für Verwendung, I für Umsetzung.</summary>
    function Relations(const AUnitName, ASymbol: string): string;
    /// <summary>Externe Symbole ohne cPrefix, jedes mit | dahinter; vorher alle Dokumente erzeugen.</summary>
    function Externals: string;
    /// <summary>Index des Projekts.</summary>
    property Index: ISymbolIndex read FIndex;
    /// <summary>Namensauflösung über Index.</summary>
    property Resolver: TNameResolver read FResolver;
  end;

  /// <summary>Gelesene SCIP-Datei: Pfade der Dokumente, Vorkommen und wozu es Symbolinformationen gibt.</summary>
  TScipTestFile = class
  private type
    /// <summary>Ein Feld einer Protobuf-Nachricht: Zahl oder Bytes.</summary>
    TField = record
      Number: Integer;
      Value: Int64;
      Bytes: TBytes;
      /// <summary>Die Bytes als Text (UTF-8).</summary>
      function Text: string;
    end;
  private
    FPaths: TArray<string>;
    /// <summary>Vorkommen: Pfad:Zeile:Spalte → Symbolname, davor "D " bei einer Definition.</summary>
    FPlaces: TDictionary<string, string>;
    /// <summary>Symbole mit Symbolinformation → Zahl ihrer Informationen.</summary>
    FInformed: TDictionary<string, Integer>;
    /// <summary>Symbol → Symbole seiner Beziehungen, mit | dazwischen.</summary>
    FRelations: TDictionary<string, string>;
    /// <summary>Externe Symbole.</summary>
    FExternals: TArray<string>;
    /// <summary>Globale Symbole → Pfad des Dokuments, das sie definiert.</summary>
    FDefined: TDictionary<string, string>;
    /// <summary>Verstöße gegen scip.proto beim Lesen, jeder mit | dahinter.</summary>
    FProblems: string;
    /// <summary>Zahl ab APosition; rückt APosition weiter.</summary>
    class function ReadNumber(const ABytes: TBytes; var APosition: Integer): Int64; static;
    /// <summary>Alle Felder der Nachricht ABytes.</summary>
    class function FieldsOf(const ABytes: TBytes): TArray<TField>; static;
    /// <summary>Erstes Feld ANumber in AFields; leer ohne.</summary>
    class function FieldOf(const AFields: TArray<TField>; ANumber: Integer): TField; static;
    procedure ReadDocument(const ABytes: TBytes);
    procedure ReadOccurrence(const APath: string; const ABytes: TBytes);
    procedure ReadInformation(const APath: string; const ABytes: TBytes);
  public
    /// <summary>Liest die Datei AFileName.</summary>
    constructor Create(const AFileName: string);
    destructor Destroy; override;
    /// <summary>Symbolname (ohne "atlas delphi ") am Vorkommen in APath an ALine, ACharacter (ab 0); davor "D " bei
    /// einer Definition; '' ohne.</summary>
    function SymbolAt(const APath: string; ALine, ACharacter: Integer): string;
    /// <summary>Verstöße: Pfade, die nicht relativ und kanonisch oder doppelt sind, globale Symbole mit zwei
    /// Definitionen oder zwei Informationen, Vorkommen ohne Symbolinformation; '' ohne.</summary>
    function Problems: string;
    /// <summary>Pfade der Dokumente in Reihenfolge der Datei, mit | dazwischen.</summary>
    function Paths: string;
    /// <summary>Externe Symbole ohne "atlas delphi ", mit | dazwischen.</summary>
    function Externals: string;
    /// <summary>Symbole der Beziehungen von ASymbol (beide ohne "atlas delphi "), mit | dazwischen.</summary>
    function RelationsOf(const ASymbol: string): string;
  end;

implementation

uses
  System.IOUtils,
  DUnitX.TestFramework,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Tests.SourceText;

constructor TScipTestProject.Create;
begin
  inherited Create;
  FTexts := TDictionary<string, string>.Create;
  FIndex := TSymbolIndex.Create;
  FResolver := TNameResolver.Create(FIndex);
end;

destructor TScipTestProject.Destroy;
begin
  FExport.Free;
  FResolver.Free;
  FTexts.Free;
  inherited;
end;

function TScipTestProject.ReadText(const AFileName: string; out AText: string): Boolean;
begin
  Result := FTexts.TryGetValue(UpperCase(AFileName), AText);
end;

function TScipTestProject.ReadInclude(const AName, AFromFile: string; out AFileName, AText: string): Boolean;
begin
  AFileName := AName;
  if Pos(':', AName) = 0 then
  begin
    AFileName := cRoot + AName;
  end;
  Result := ReadText(AFileName, AText);
end;

procedure TScipTestProject.AddUnit(const AUnitName, AText: string);
var
  mFile: string;
begin
  mFile := cRoot + AUnitName + '.pas';
  FTexts.AddOrSetValue(UpperCase(mFile), AText);
  FFiles := FFiles + [mFile];
  FIndex.AddUnit(TIndexExtractor.ExtractText(AText, mFile, nil, ReadInclude));
end;

procedure TScipTestProject.AddLibrary(const AUnitName, AText: string);
var
  mUnit: TUnitIndex;
begin
  FTexts.AddOrSetValue(UpperCase(cLibrary + AUnitName + '.pas'), AText);
  mUnit := TIndexExtractor.ExtractText(AText, cLibrary + AUnitName + '.pas', nil);
  mUnit.Library_ := True;
  FIndex.AddUnit(mUnit);
end;

procedure TScipTestProject.AddInclude(const AFileName, AText: string);
begin
  FTexts.AddOrSetValue(UpperCase(AFileName), AText);
end;

function TScipTestProject.Export_: TScipExport;
var
  mSource: TScipExportSource;
begin
  if FExport = nil then
  begin
    mSource := Default(TScipExportSource);
    mSource.Index := FIndex;
    mSource.ReadText := ReadText;
    mSource.Root := cRoot;
    mSource.Files := FFiles;
    FExport := TScipExport.Create(mSource);
  end;
  Result := FExport;
end;

function TScipTestProject.Document(const AUnitName: string): TScipDocument;
var
  mUnit: TUnitIndex;
begin
  Assert.IsTrue(FIndex.FindUnit(AUnitName, mUnit), AUnitName);
  Assert.IsTrue(Export_.Document(FResolver, mUnit, Result), AUnitName);
end;

function TScipTestProject.OccurrenceAt(const AUnitName, AMarker: string; AOccurrence: Integer): TScipOccurrence;
var
  mText: string;
  mPosition: TTextPosition;
  mOccurrence: TScipOccurrence;
begin
  Assert.IsTrue(ReadText(cRoot + AUnitName + '.pas', mText), AUnitName);
  mPosition := TTestSource.PositionOf(mText, AMarker, AOccurrence);
  Result := Default(TScipOccurrence);
  for mOccurrence in Document(AUnitName).Occurrences do
  begin
    if mOccurrence.Range.StartPos = mPosition then
    begin
      Assert.AreEqual('', Result.Symbol, 'zwei Vorkommen an ' + AMarker);
      Result := mOccurrence;
    end;
  end;
end;

function TScipTestProject.SymbolAt(const AUnitName, AMarker: string; AOccurrence: Integer): string;
var
  mOccurrence: TScipOccurrence;
begin
  mOccurrence := OccurrenceAt(AUnitName, AMarker, AOccurrence);
  Result := StringReplace(mOccurrence.Symbol, cPrefix, '', []);
  if mOccurrence.Roles and cScipRoleDefinition <> 0 then
  begin
    Result := 'D ' + Result;
  end;
  if mOccurrence.Roles and cScipRoleImport <> 0 then
  begin
    Result := 'I ' + Result;
  end;
end;

function TScipTestProject.SymbolAt(const AUnitName, AMarker: string): string;
begin
  Result := SymbolAt(AUnitName, AMarker, 1);
end;

function TScipTestProject.TextAt(const AUnitName, AMarker: string): string;
var
  mText: string;
  mRange: TTextRange;
  mLines: TArray<string>;
begin
  mRange := OccurrenceAt(AUnitName, AMarker, 1).Range;
  Assert.AreEqual(mRange.StartPos.Line, mRange.EndPos.Line);
  ReadText(cRoot + AUnitName + '.pas', mText);
  mLines := mText.Split([#10]);
  Result := Copy(mLines[mRange.StartPos.Line], mRange.StartPos.Character + 1,
    mRange.EndPos.Character - mRange.StartPos.Character);
end;

function TScipTestProject.Information(const AUnitName, ASymbol: string): TScipSymbolInformation;
var
  mInfo: TScipSymbolInformation;
begin
  Result := Default(TScipSymbolInformation);
  for mInfo in Document(AUnitName).Symbols do
  begin
    if mInfo.Symbol = cPrefix + ASymbol then
    begin
      Assert.AreEqual('', Result.Symbol, 'doppelt: ' + ASymbol);
      Result := mInfo;
    end;
  end;
  Assert.AreEqual(cPrefix + ASymbol, Result.Symbol, 'keine Symbolinformation');
end;

function TScipTestProject.Relations(const AUnitName, ASymbol: string): string;
var
  mRelationship: TScipRelationship;
begin
  Result := '';
  for mRelationship in Information(AUnitName, ASymbol).Relationships do
  begin
    if Result <> '' then
    begin
      Result := Result + '|';
    end;
    if mRelationship.IsReference then
    begin
      Result := Result + 'R';
    end;
    if mRelationship.IsImplementation then
    begin
      Result := Result + 'I';
    end;
    Result := Result + ' ' + StringReplace(mRelationship.Symbol, cPrefix, '', []);
  end;
end;

function TScipTestProject.Externals: string;
var
  mFile: string;
  mUnit: TUnitIndex;
  mInfo: TScipSymbolInformation;
begin
  for mFile in FFiles do
  begin
    Assert.IsTrue(FIndex.FindFile(mFile, mUnit), mFile);
    Document(mUnit.UnitName);
  end;
  Result := '';
  for mInfo in Export_.ExternalSymbols do
  begin
    Result := Result + StringReplace(mInfo.Symbol, cPrefix, '', []) + '|';
  end;
end;

{ TScipTestFile.TField }

function TScipTestFile.TField.Text: string;
begin
  Result := TEncoding.UTF8.GetString(Bytes);
end;

{ TScipTestFile }

constructor TScipTestFile.Create(const AFileName: string);
var
  mField: TField;
begin
  inherited Create;
  FPlaces := TDictionary<string, string>.Create;
  FInformed := TDictionary<string, Integer>.Create;
  FRelations := TDictionary<string, string>.Create;
  FDefined := TDictionary<string, string>.Create;
  for mField in FieldsOf(TFile.ReadAllBytes(AFileName)) do
  begin
    case mField.Number of
      2:
        ReadDocument(mField.Bytes);
      3:
        FExternals := FExternals + [FieldOf(FieldsOf(mField.Bytes), 1).Text];
    end;
  end;
end;

destructor TScipTestFile.Destroy;
begin
  FDefined.Free;
  FRelations.Free;
  FInformed.Free;
  FPlaces.Free;
  inherited;
end;

class function TScipTestFile.ReadNumber(const ABytes: TBytes; var APosition: Integer): Int64;
var
  mShift: Integer;
begin
  Result := 0;
  mShift := 0;
  repeat
    Result := Result or (Int64(ABytes[APosition] and $7F) shl mShift);
    Inc(mShift, 7);
    Inc(APosition);
  until ABytes[APosition - 1] < $80;
end;

class function TScipTestFile.FieldsOf(const ABytes: TBytes): TArray<TField>;
var
  mFields: TList<TField>;
  mField: TField;
  mPosition, mKey, mSize: Integer;
begin
  mFields := TList<TField>.Create;
  try
    mPosition := 0;
    while mPosition < Length(ABytes) do
    begin
      mField := Default(TField);
      mKey := Integer(ReadNumber(ABytes, mPosition));
      mField.Number := mKey shr 3;
      mField.Value := ReadNumber(ABytes, mPosition);
      // Art 0 ist eine Zahl, sonst schreibt der Export nur Art 2: Länge und Bytes.
      if mKey and 7 <> 0 then
      begin
        mSize := Integer(mField.Value);
        mField.Bytes := Copy(ABytes, mPosition, mSize);
        Inc(mPosition, mSize);
      end;
      mFields.Add(mField);
    end;
    Result := mFields.ToArray;
  finally
    mFields.Free;
  end;
end;

class function TScipTestFile.FieldOf(const AFields: TArray<TField>; ANumber: Integer): TField;
var
  mField: TField;
begin
  Result := Default(TField);
  for mField in AFields do
  begin
    if mField.Number = ANumber then
    begin
      Exit(mField);
    end;
  end;
end;

procedure TScipTestFile.ReadDocument(const ABytes: TBytes);
var
  mFields: TArray<TField>;
  mField: TField;
  mPath, mPart: string;
begin
  mFields := FieldsOf(ABytes);
  mPath := FieldOf(mFields, 1).Text;
  for mPart in FPaths do
  begin
    if SameText(mPart, mPath) then
    begin
      FProblems := FProblems + 'Pfad doppelt: ' + mPath + '|';
    end;
  end;
  FPaths := FPaths + [mPath];
  for mPart in mPath.Split(['/']) do
  begin
    if (mPart = '') or (mPart = '.') or (mPart = '..') or (Pos(':', mPart) > 0) or (Pos('\', mPart) > 0) then
    begin
      FProblems := FProblems + 'Pfad nicht relativ: ' + mPath + '|';
    end;
  end;
  for mField in mFields do
  begin
    case mField.Number of
      2:
        ReadOccurrence(mPath, mField.Bytes);
      3:
        ReadInformation(mPath, mField.Bytes);
    end;
  end;
end;

procedure TScipTestFile.ReadInformation(const APath: string; const ABytes: TBytes);
var
  mFields: TArray<TField>;
  mField: TField;
  mSymbol, mRelations: string;
  mCount: Integer;
begin
  mFields := FieldsOf(ABytes);
  mSymbol := FieldOf(mFields, 1).Text;
  if mSymbol.StartsWith('local ') then
  begin
    mSymbol := APath + ' ' + mSymbol;
  end;
  if not FInformed.TryGetValue(mSymbol, mCount) then
  begin
    mCount := 0;
  end;
  FInformed.AddOrSetValue(mSymbol, mCount + 1);
  mRelations := '';
  for mField in mFields do
  begin
    if mField.Number = 4 then
    begin
      if mRelations <> '' then
      begin
        mRelations := mRelations + '|';
      end;
      mRelations := mRelations + FieldOf(FieldsOf(mField.Bytes), 1).Text;
    end;
  end;
  FRelations.AddOrSetValue(mSymbol, mRelations);
end;

procedure TScipTestFile.ReadOccurrence(const APath: string; const ABytes: TBytes);
var
  mFields: TArray<TField>;
  mSymbol, mOther: string;
  mRange: TBytes;
  mPosition: Integer;
  mLine, mCharacter: Int64;
begin
  mFields := FieldsOf(ABytes);
  mSymbol := FieldOf(mFields, 2).Text;
  mRange := FieldOf(mFields, 1).Bytes;
  mPosition := 0;
  mLine := ReadNumber(mRange, mPosition);
  mCharacter := ReadNumber(mRange, mPosition);
  if FieldOf(mFields, 3).Value and cScipRoleDefinition <> 0 then
  begin
    if not mSymbol.StartsWith('local ') then
    begin
      if FDefined.TryGetValue(mSymbol, mOther) then
      begin
        FProblems := FProblems + 'zwei Definitionen: ' + mSymbol + ' in ' + mOther + ' und ' + APath + '|';
      end;
      FDefined.AddOrSetValue(mSymbol, APath);
    end;
    mSymbol := 'D ' + mSymbol;
  end;
  FPlaces.AddOrSetValue(Format('%s:%d:%d', [APath, mLine, mCharacter]), mSymbol);
end;

function TScipTestFile.SymbolAt(const APath: string; ALine, ACharacter: Integer): string;
begin
  if not FPlaces.TryGetValue(Format('%s:%d:%d', [APath, ALine, ACharacter]), Result) then
  begin
    Result := '';
  end;
  Result := StringReplace(Result, 'atlas delphi ', '', []);
end;

function TScipTestFile.Problems: string;
var
  mPlace: TPair<string, string>;
  mInformed: TPair<string, Integer>;
  mSymbol: string;
  mExternal: Boolean;
begin
  Result := FProblems;
  for mInformed in FInformed do
  begin
    if mInformed.Value > 1 then
    begin
      Result := Result + 'zwei Symbolinformationen: ' + mInformed.Key + '|';
    end;
  end;
  for mPlace in FPlaces do
  begin
    mSymbol := StringReplace(mPlace.Value, 'D ', '', []);
    if mSymbol.StartsWith('local ') then
    begin
      mSymbol := Copy(mPlace.Key, 1, Pos(':', mPlace.Key) - 1) + ' ' + mSymbol;
    end;
    mExternal := ('|' + string.Join('|', FExternals) + '|').Contains('|' + mSymbol + '|');
    if mExternal and FInformed.ContainsKey(mSymbol) then
    begin
      Result := Result + 'extern und mit Dokument: ' + mSymbol + '|';
    end;
    if not mExternal and not FInformed.ContainsKey(mSymbol) then
    begin
      Result := Result + 'keine Symbolinformation: ' + mPlace.Key + ' ' + mSymbol + '|';
    end;
  end;
end;

function TScipTestFile.Paths: string;
begin
  Result := string.Join('|', FPaths);
end;

function TScipTestFile.Externals: string;
begin
  Result := StringReplace(string.Join('|', FExternals), 'atlas delphi ', '', [rfReplaceAll]);
end;

function TScipTestFile.RelationsOf(const ASymbol: string): string;
begin
  if not FRelations.TryGetValue('atlas delphi ' + ASymbol, Result) then
  begin
    Result := 'fehlt';
  end;
  Result := StringReplace(Result, 'atlas delphi ', '', [rfReplaceAll]);
end;

end.
