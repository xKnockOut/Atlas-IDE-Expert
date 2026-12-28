/// <summary>Sammelt die bedingten Symbole eines Projekts von der Platte (#572): Projektoptionen, Quelldateien,
/// Include-Dateien.</summary>
/// <remarks>
/// Übersicht über die bedingten Symbole eines Projekts (#572), gesammelt von der Platte: die Projektoptionen der .dproj
/// (DCC_Define je Konfiguration und Plattform), die Dateien des Projekts (Hauptdatei und Units mit Pfad) mit ihren
/// Include-Dateien und die Symbole von außen (conditionals.external). Das Ergebnis ist TConditionalOverview aus
/// Atlas.Common.Projects.ConditionalSymbols; den Bericht daraus bildet
/// Atlas.Common.Projects.ConditionalReport.</remarks>
unit Atlas.Common.Projects.ConditionalOverview;

interface

uses
  System.SysUtils,
  Atlas.Common.Pascal.IncludeFiles,
  Atlas.Common.Projects.ConditionalSymbols;

type
  TConditionalCollector = class
  public
    /// <summary>Übersicht für die Projektdatei AProjectFile; AExternal sind die Symbole von außen. Gelesen wird über
    /// AReadText und AFileExists (Platte oder Testdaten). EProjectError, wenn die Projektdatei nicht lesbar oder kein
    /// gültiges XML ist. Ohne AFileExists und AReadText (nil) gilt das Dateisystem.</summary>
    class function Collect(const AProjectFile: string; const AExternal: TArray<string>;
      const AFileExists: TIncludeFileExists; const AReadText: TIncludeReadText): TConditionalOverview; static;
    /// <summary>Text der Projektdatei AProjectFile. Sind AFileExists und AReadText nil, setzt die Routine das
    /// Dateisystem ein. EProjectError, wenn die Datei nicht lesbar ist.</summary>
    class function ReadProject(const AProjectFile: string; var AFileExists: TIncludeFileExists;
      var AReadText: TIncludeReadText): string; static;
    /// <summary>Quelldateien des Projekts (.dproj-Text AText): Hauptdatei und Units mit Pfad, ohne Doppelte;
    /// AFileExists entscheidet über Einträge ohne Endung.</summary>
    class function SourceFiles(const AProjectFile, AText: string; const AFileExists: TIncludeFileExists):
      TArray<string>; static;
  end;

implementation

uses
  System.Generics.Collections,
  System.StrUtils,
  Atlas.Text.PathKeys,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.ConditionalScanner,
  Atlas.Common.Pascal.Preprocessor,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Projects.DprojReader;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TConditionalOverviewText = (NotReadable);

const
  cTexts: array[TConditionalOverviewText] of TAtlasText = (
    (De: 'Die Projektdatei %s ist nicht lesbar.'; En: 'The project file %s cannot be read.'));

{$SCOPEDENUMS OFF}

  cSourceExtensions: array[0..2] of string = ('.pas', '.dpr', '.dpk');

/// <summary>Nimmt AFileName in AList, wenn es eine Quelldatei ist und noch nicht darin steht.</summary>
procedure AddSource(const AList: TList<string>; const ASeen: TDictionary<string, Boolean>; const AFileName: string);
begin
  if (AFileName <> '') and MatchText(ExtractFileExt(AFileName), cSourceExtensions) and
    not ASeen.ContainsKey(TPathKeys.KeyOf(AFileName)) then
  begin
    ASeen.Add(TPathKeys.KeyOf(AFileName), True);
    AList.Add(AFileName);
  end;
end;

{ TConditionalCollector }

class function TConditionalCollector.SourceFiles(const AProjectFile, AText: string;
  const AFileExists: TIncludeFileExists): TArray<string>;
var
  mOptions: TDprojOptions;
  mInfo: TProjectInfo;
  mUnit: TProjectUnit;
  mSeen: TDictionary<string, Boolean>;
  mList: TList<string>;
begin
  mOptions := Default(TDprojOptions);
  mOptions.FileExists :=
    function(AName: string): Boolean
    begin
      Result := AFileExists(AName);
    end;
  mInfo := TDprojReader.Read(AProjectFile, AText, mOptions);
  mSeen := TDictionary<string, Boolean>.Create;
  mList := TList<string>.Create;
  try
    AddSource(mList, mSeen, mInfo.MainSource);
    for mUnit in mInfo.Units do
    begin
      AddSource(mList, mSeen, mUnit.FileName);
    end;
    Result := mList.ToArray;
  finally
    mList.Free;
    mSeen.Free;
  end;
end;

class function TConditionalCollector.ReadProject(const AProjectFile: string; var AFileExists: TIncludeFileExists;
  var AReadText: TIncludeReadText): string;
begin
  if not Assigned(AFileExists) then
  begin
    AFileExists := TIncludeFiles.DiskExists();
  end;
  if not Assigned(AReadText) then
  begin
    AReadText := TIncludeFiles.DiskReadText();
  end;
  if not AReadText(AProjectFile, Result) then
  begin
    raise EProjectError.Create(cTexts[TConditionalOverviewText.NotReadable].Fmt([AProjectFile]));
  end;
end;

class function TConditionalCollector.Collect(const AProjectFile: string; const AExternal: TArray<string>;
  const AFileExists: TIncludeFileExists; const AReadText: TIncludeReadText): TConditionalOverview;
var
  mText, mFileName: string;
  mSymbols: TProjectSymbols;
  mResolve: TIncludeResolver;
  mFiles: TArray<TConditionalFile>;
  mFile: TConditionalFile;
  mExists: TIncludeFileExists;
  mRead: TIncludeReadText;
begin
  mExists := AFileExists;
  mRead := AReadText;
  mText := ReadProject(AProjectFile, mExists, mRead);
  mSymbols := TProjectConditionals.Read(AProjectFile, mText);
  mResolve := TIncludeFiles.Resolver(mSymbols.SearchPaths, mExists, mRead);
  mFiles := nil;
  for mFileName in SourceFiles(AProjectFile, mText, mExists) do
  begin
    if mRead(mFileName, mText) then
    begin
      mFile.FileName := mFileName;
      mFile.Scan := TConditionalScanner.Scan(mText, mFileName, mResolve);
      mFiles := mFiles + [mFile];
    end;
  end;
  Result := TConditionalOverviews.Build(mSymbols, mFiles, AExternal);
  Result.Project := AProjectFile;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Projects.ConditionalOverview', cTexts);

end.
