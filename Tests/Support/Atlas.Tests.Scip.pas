unit Atlas.Tests.Scip;

// Kleines Projekt im Speicher für die Tests des SCIP-Exports (#3959): Units, Bibliotheks-Units und Include-Dateien
// unter cRoot, dazu Dokumente und Symbolnamen an markierten Stellen.

interface

uses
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

implementation

uses
  System.SysUtils,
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

end.
