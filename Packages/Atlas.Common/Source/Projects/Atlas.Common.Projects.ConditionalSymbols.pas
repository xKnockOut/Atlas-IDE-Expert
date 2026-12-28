/// <summary>Bedingte Symbole eines Projekts (#572): Symbole der Projektoptionen, Bekanntheit an einer Stelle und
/// Übersicht.</summary>
/// <remarks>
/// Bedingte Symbole eines Projekts (#572): die Symbole der Projektoptionen (DCC_Define) in allen Konfigurationen und
/// Plattformen der .dproj, dazu die Frage, ob ein Symbol an einer Stelle bekannt ist, und die Übersicht über alle
/// Symbole eines Projekts.
///
/// Bekannt ist ein Symbol in einer Datei, wenn es eine der Quellen gibt, aus denen der Compiler es nimmt:
///   - Vorgabe des Compilers für irgendeine Plattform oder Version (MSWINDOWS, WIN64, VER370 …),
///   - DCC_Define einer Konfiguration oder Plattform der .dproj (auch wenn es nur in Release gesetzt ist),
///   - {$DEFINE} in der Datei selbst oder in ihren Include-Dateien (Delphi reicht Definitionen nicht von Unit zu
///     Unit weiter),
///   - ein Symbol aus conditionals.external, das der Build von außen setzt (Kommandozeile, Build-Server).
/// Die Übersicht fasst je Symbol zusammen: Abfragen, Definitionen, Konfigurationen mit dem Symbol und was davon
/// fehlt (nie definiert, nie abgefragt).</remarks>
unit Atlas.Common.Projects.ConditionalSymbols;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.ConditionalScanner;

type
  /// <summary>Symbol aus den Projektoptionen mit den Spalten (Konfiguration, Plattform), in denen es gilt.</summary>
  TProjectSymbol = record
    /// <summary>Großschreibung.</summary>
    Name: string;
    /// <summary>Spalten wie "Debug, Win64" oder "Basis", in der Reihenfolge der Datei.</summary>
    Columns: TArray<string>;
  end;

  TProjectSymbols = record
    /// <summary>Alle Spalten der .dproj.</summary>
    Columns: TArray<string>;
    Symbols: TArray<TProjectSymbol>;
    /// <summary>Suchpfade der .dproj über alle Spalten (absolut, ohne Doppelte), auch für {$I}-Dateien.</summary>
    SearchPaths: TArray<string>;
  end;

  TProjectConditionals = class
  public
    /// <summary>Symbole der Projektoptionen aus AText der .dproj AFileName; je Datei gemerkt, solange sich ihr Text
    /// nicht ändert. EProjectError bei ungültigem XML.</summary>
    class function Read(const AFileName, AText: string): TProjectSymbols; static;
    /// <summary>Vergisst die gemerkten Dateien.</summary>
    class procedure Forget; static;
  end;

  /// <summary>Welche Symbole in einer Datei bekannt sind (siehe Kopf der Unit) und welches bei einem Tippfehler
  /// gemeint war.</summary>
  TConditionalKnown = class
  private
    FNames: TDictionary<string, Boolean>;
    FOrder: TList<string>;
    /// <summary>Merkt AName in Großschreibung und Reihenfolge; leere und schon bekannte Namen zählen nicht.</summary>
    procedure Add(const AName: string);
  public
    /// <summary>AProject: Symbole der Projektoptionen (Spalten ohne Belang), AScan: {$DEFINE} der Datei und ihrer
    /// Includes, AExternal: Symbole von außen.</summary>
    constructor Create(const AProject: TProjectSymbols; const AScan: TConditionalScan;
      const AExternal: TArray<string>);
    destructor Destroy; override;
    /// <summary>Kennt der Compiler ASymbol oder ist es in der Datei bekannt?</summary>
    function IsKnown(const ASymbol: string): Boolean;
    /// <summary>Ähnlichstes bekanntes Symbol für einen Tippfehler; '' ohne passendes.</summary>
    function Suggestion(const ASymbol: string): string;
  end;

  /// <summary>Stelle in einer Datei des Projekts.</summary>
  TConditionalPlace = record
    FileName: string;
    Range: TTextRange;
  end;

  /// <summary>Gelesene Direktiven einer Datei des Projekts.</summary>
  TConditionalFile = record
    FileName: string;
    Scan: TConditionalScan;
  end;

  {$SCOPEDENUMS ON}
  /// <summary>Befund zu einem Symbol: Unknown = mindestens eine Abfrage hat in ihrer Datei immer dasselbe Ergebnis
  /// (Regel undefined-conditional), Unused = gesetzt, aber nie abgefragt.</summary>
  TConditionalStatus = (Ok, Unknown, Unused);
  {$SCOPEDENUMS OFF}

  /// <summary>Ein Symbol in der Übersicht.</summary>
  TConditionalEntry = record
    /// <summary>Großschreibung.</summary>
    Name: string;
    /// <summary>Alle Abfragen in den Dateien des Projekts.</summary>
    Queries: TArray<TConditionalPlace>;
    /// <summary>Die Abfragen, bei denen das Symbol in der eigenen Datei nicht bekannt ist: Der Zweig ist dort nie
    /// aktiv (Regel undefined-conditional). Leer in Dateien mit unlesbaren Include-Dateien.</summary>
    Unknown: TArray<TConditionalPlace>;
    /// <summary>Alle {$DEFINE} in den Dateien des Projekts.</summary>
    Definitions: TArray<TConditionalPlace>;
    /// <summary>Spalten der Projektoptionen, in denen das Symbol gesetzt ist.</summary>
    Columns: TArray<string>;
    /// <summary>Setzt der Compiler das Symbol selbst (irgendeine Plattform oder Version)?</summary>
    Compiler: Boolean;
    /// <summary>Steht es in conditionals.external?</summary>
    External: Boolean;
    /// <summary>Gesetzt in den Projektoptionen oder mit {$DEFINE}, aber nie abgefragt.</summary>
    function Unused: Boolean;
    /// <summary>Befund: unbekannt vor ungenutzt vor in Ordnung.</summary>
    function Status: TConditionalStatus;
  end;

  TConditionalOverview = record
    /// <summary>Projektdatei (.dproj), zu der die Übersicht gehört; '' ohne.</summary>
    Project: string;
    /// <summary>Alle Spalten der Projektoptionen.</summary>
    Columns: TArray<string>;
    /// <summary>Nach Namen sortiert.</summary>
    Entries: TArray<TConditionalEntry>;
    /// <summary>Gelesene Dateien des Projekts ohne Include-Dateien.</summary>
    Files: Integer;
    /// <summary>Mindestens eine Include-Datei war nicht lesbar: Symbole darin sind unbekannt.</summary>
    Uncertain: Boolean;
  end;

  TConditionalOverviews = class
  public
    /// <summary>Übersicht über AFiles mit den Symbolen AProject der Projektoptionen und AExternal von außen.</summary>
    class function Build(const AProject: TProjectSymbols; const AFiles: TArray<TConditionalFile>;
      const AExternal: TArray<string>): TConditionalOverview; static;
  end;

implementation

uses
  System.Generics.Defaults,
  System.StrUtils,
  Atlas.Text.Defines,
  Atlas.Text.Fuzzy,
  Atlas.Text.Locked,
  Atlas.Text.PathKeys,
  Atlas.Common.Pascal.Preprocessor,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Projects.Options;

type
  /// <summary>Gemerkte Symbole einer .dproj samt dem Text, aus dem sie stammen.</summary>
  TProjectEntry = record
    Text: string;
    Symbols: TProjectSymbols;
  end;

  /// <summary>Die gemerkten .dproj; hier liegt auch die Sperre, denn Prüfläufe rechnen nebeneinander.</summary>
  TProjectCache = record
  public class var
    FLock: TObject;
    FFiles: TDictionary<string, TProjectEntry>;
  end;

const
  /// <summary>So viele Projekte werden gemerkt; bei mehr beginnt der Speicher von vorn.</summary>
  cMaxProjects = 64;

{ TProjectConditionals }

/// <summary>Eine Spalte je Konfiguration und Plattform der Datei, dazu die Basis.</summary>
function ReadSymbols(const AFileName, AText: string): TProjectSymbols;
var
  mInfo: TProjectInfo;
  mOrder: TList<string>;
  mColumns: TObjectDictionary<string, TList<string>>;
  mName, mKey, mCaption: string;
  mList: TList<string>;
  mSymbol: TProjectSymbol;
begin
  Result := Default(TProjectSymbols);
  mOrder := TList<string>.Create;
  mColumns := TObjectDictionary<string, TList<string>>.Create([doOwnsValues]);
  try
    for mInfo in TProjectOptions.ReadAll(AFileName, AText, True) do
    begin
      mCaption := TProjectOptions.Column(mInfo).Caption;
      Result.Columns := Result.Columns + [mCaption];
      for mName in mInfo.SearchPaths do
      begin
        if not MatchText(mName, Result.SearchPaths) then
        begin
          Result.SearchPaths := Result.SearchPaths + [mName];
        end;
      end;
      for mName in mInfo.Defines do
      begin
        mKey := UpperCase(mName);
        if TPascalPreprocessor.IsSwitchEntry(mName) then
        begin
          Continue;
        end;
        if not mColumns.TryGetValue(mKey, mList) then
        begin
          mList := TList<string>.Create;
          mColumns.Add(mKey, mList);
          mOrder.Add(mKey);
        end;
        mList.Add(mCaption);
      end;
    end;
    for mKey in mOrder do
    begin
      mSymbol.Name := mKey;
      mSymbol.Columns := mColumns[mKey].ToArray;
      Result.Symbols := Result.Symbols + [mSymbol];
    end;
  finally
    mColumns.Free;
    mOrder.Free;
  end;
end;

class function TProjectConditionals.Read(const AFileName, AText: string): TProjectSymbols;
var
  mKey: string;
  mEntry: TProjectEntry;
begin
  mKey := TPathKeys.KeyOf(AFileName);
  TMonitor.Enter(TProjectCache.FLock);
  try
    if TProjectCache.FFiles.TryGetValue(mKey, mEntry) and (mEntry.Text = AText) then
    begin
      Exit(mEntry.Symbols);
    end;
  finally
    TMonitor.Exit(TProjectCache.FLock);
  end;
  Result := ReadSymbols(AFileName, AText);
  mEntry.Text := AText;
  mEntry.Symbols := Result;
  TMonitor.Enter(TProjectCache.FLock);
  try
    if TProjectCache.FFiles.Count >= cMaxProjects then
    begin
      TProjectCache.FFiles.Clear;
    end;
    TProjectCache.FFiles.AddOrSetValue(mKey, mEntry);
  finally
    TMonitor.Exit(TProjectCache.FLock);
  end;
end;

class procedure TProjectConditionals.Forget;
begin
  TMonitor.Enter(TProjectCache.FLock);
  try
    TProjectCache.FFiles.Clear;
  finally
    TMonitor.Exit(TProjectCache.FLock);
  end;
end;

{ TConditionalKnown }

constructor TConditionalKnown.Create(const AProject: TProjectSymbols; const AScan: TConditionalScan;
  const AExternal: TArray<string>);
var
  mSymbol: TProjectSymbol;
  mName: string;
begin
  inherited Create;
  FNames := TDictionary<string, Boolean>.Create;
  FOrder := TList<string>.Create;
  for mSymbol in AProject.Symbols do
  begin
    Add(mSymbol.Name);
  end;
  for mName in AScan.Defined do
  begin
    Add(mName);
  end;
  for mName in AExternal do
  begin
    Add(mName);
  end;
end;

destructor TConditionalKnown.Destroy;
begin
  FOrder.Free;
  FNames.Free;
  inherited Destroy;
end;

procedure TConditionalKnown.Add(const AName: string);
begin
  if (Trim(AName) <> '') and not FNames.ContainsKey(UpperCase(Trim(AName))) then
  begin
    FNames.Add(UpperCase(Trim(AName)), True);
    FOrder.Add(UpperCase(Trim(AName)));
  end;
end;

function TConditionalKnown.IsKnown(const ASymbol: string): Boolean;
begin
  Result := FNames.ContainsKey(UpperCase(ASymbol)) or TTextDefines.IsCompilerSymbol(ASymbol);
end;

function TConditionalKnown.Suggestion(const ASymbol: string): string;
begin
  Result := TTextFuzzy.Closest(UpperCase(ASymbol), FOrder.ToArray + TTextDefines.CompilerSymbols);
end;

{ TConditionalEntry }

function TConditionalEntry.Unused: Boolean;
begin
  Result := (Length(Queries) = 0) and ((Length(Columns) > 0) or (Length(Definitions) > 0)) and not External;
end;

function TConditionalEntry.Status: TConditionalStatus;
begin
  Result := TConditionalStatus.Ok;
  if Length(Unknown) > 0 then
  begin
    Result := TConditionalStatus.Unknown;
  end
  else if Unused then
  begin
    Result := TConditionalStatus.Unused;
  end;
end;

{ TConditionalOverviews }

/// <summary>Eintrag zu AName, angelegt beim ersten Zugriff.</summary>
function EntryOf(const AEntries: TDictionary<string, TConditionalEntry>; const AName: string): TConditionalEntry;
begin
  if not AEntries.TryGetValue(AName, Result) then
  begin
    Result := Default(TConditionalEntry);
    Result.Name := AName;
    Result.Compiler := TTextDefines.IsCompilerSymbol(AName);
  end;
end;

/// <summary>Fügt die Stelle hinzu, wenn die Datei (auch eine Include-Datei, die mehrere Units einbinden) sie noch nicht
/// enthält.</summary>
function WithPlace(const APlaces: TArray<TConditionalPlace>; const APlace: TConditionalPlace):
  TArray<TConditionalPlace>;
var
  mPlace: TConditionalPlace;
begin
  for mPlace in APlaces do
  begin
    if TPathKeys.Same(mPlace.FileName, APlace.FileName) and
      (mPlace.Range.StartPos.Line = APlace.Range.StartPos.Line) and
      (mPlace.Range.StartPos.Character = APlace.Range.StartPos.Character) then
    begin
      Exit(APlaces);
    end;
  end;
  Result := APlaces + [APlace];
end;

procedure AddSite(const AEntries: TDictionary<string, TConditionalEntry>; const AFile: TConditionalFile;
  const ASite: TConditionalSite; const AKnown: TConditionalKnown);
var
  mEntry: TConditionalEntry;
  mPlace: TConditionalPlace;
begin
  if ASite.Kind = TConditionalSiteKind.Undefine then
  begin
    Exit;
  end;
  mEntry := EntryOf(AEntries, ASite.Name);
  mPlace.FileName := ASite.FileName;
  if mPlace.FileName = '' then
  begin
    mPlace.FileName := AFile.FileName;
  end;
  mPlace.Range := ASite.Range;
  if ASite.Kind = TConditionalSiteKind.Define then
  begin
    mEntry.Definitions := WithPlace(mEntry.Definitions, mPlace);
  end
  else
  begin
    mEntry.Queries := WithPlace(mEntry.Queries, mPlace);
    if (Length(AFile.Scan.Missing) = 0) and not AKnown.IsKnown(ASite.Name) then
    begin
      mEntry.Unknown := WithPlace(mEntry.Unknown, mPlace);
    end;
  end;
  AEntries.AddOrSetValue(ASite.Name, mEntry);
end;

class function TConditionalOverviews.Build(const AProject: TProjectSymbols; const AFiles: TArray<TConditionalFile>;
  const AExternal: TArray<string>): TConditionalOverview;
var
  mEntries: TDictionary<string, TConditionalEntry>;
  mEntry: TConditionalEntry;
  mFile: TConditionalFile;
  mSite: TConditionalSite;
  mSymbol: TProjectSymbol;
  mKnown: TConditionalKnown;
  mName: string;
begin
  Result := Default(TConditionalOverview);
  Result.Columns := AProject.Columns;
  Result.Files := Length(AFiles);
  mEntries := TDictionary<string, TConditionalEntry>.Create;
  try
    for mFile in AFiles do
    begin
      Result.Uncertain := Result.Uncertain or (Length(mFile.Scan.Missing) > 0);
      mKnown := TConditionalKnown.Create(AProject, mFile.Scan, AExternal);
      try
        for mSite in mFile.Scan.Sites do
        begin
          AddSite(mEntries, mFile, mSite, mKnown);
        end;
      finally
        mKnown.Free;
      end;
    end;
    for mSymbol in AProject.Symbols do
    begin
      mEntry := EntryOf(mEntries, mSymbol.Name);
      mEntry.Columns := mSymbol.Columns;
      mEntries.AddOrSetValue(mSymbol.Name, mEntry);
    end;
    for mName in AExternal do
    begin
      mEntry := EntryOf(mEntries, UpperCase(Trim(mName)));
      mEntry.External := True;
      mEntries.AddOrSetValue(mEntry.Name, mEntry);
    end;
    Result.Entries := mEntries.Values.ToArray;
  finally
    mEntries.Free;
  end;
  TArray.Sort<TConditionalEntry>(Result.Entries, TComparer<TConditionalEntry>.Construct(
    function(const ALeft, ARight: TConditionalEntry): Integer
    begin
      Result := CompareText(ALeft.Name, ARight.Name);
    end));
end;

initialization
  TProjectCache.FLock := TAtlasSharedLock.New;
  // Anfangsgröße statt Wachsen beim ersten Projekt: Die Tabelle lebt so lange wie der Prozess.
  TProjectCache.FFiles := TDictionary<string, TProjectEntry>.Create(cMaxProjects);

finalization
  FreeAndNil(TProjectCache.FFiles);
  FreeAndNil(TProjectCache.FLock);

end.
