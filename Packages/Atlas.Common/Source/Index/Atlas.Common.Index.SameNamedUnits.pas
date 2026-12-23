/// <summary>Wählt unter gleichnamigen Units mehrerer Projekte die, die eine Datei meint.</summary>
/// <remarks>
/// Ein Ordner kann mehrere Programme mit gleichnamigen Units enthalten (Main, Settings). Der Index führt unter einem
/// Unit-Namen nur eine Datei; TNameResolver.UnitChoice fragt darum hier nach der gemeinten:
///   1. eine Datei, die ein Projekt mit der fragenden teilt,
///   2. für Projektdateien und Bibliotheks-Units die Unit, die das Projekt selbst findet (AddLibrary),
///   3. sonst die nächste: die mit den meisten gemeinsamen Ordnern, dann die mit den wenigsten eigenen.
/// Der Pfad einer uses-Liste (Main in '..\Alt\Main.pas') zählt nicht. Programme und Packages (.dpr, .dpk) werden nie
/// gewählt, sie stehen in keiner uses-Liste. Nach dem Aufbau nur gelesen und von mehreren Threads benutzbar.</remarks>
unit Atlas.Common.Index.SameNamedUnits;

interface

uses
  System.Generics.Collections,
  Atlas.Common.Index.Contract;

type
  /// <summary>Nummern der Projekte, zu denen AFileName gehört; leer ohne.</summary>
  TFileProjectsFunc = reference to function(const AFileName: string): TArray<Integer>;

  /// <summary>Unit-Namen mit ihren Dateien.</summary>
  TSameNamedUnits = class
  private type
    /// <summary>Alles, was unter einem Unit-Namen bekannt ist.</summary>
    TNamedFiles = class
    private
      /// <summary>Units des Ziels und der Projekte.</summary>
      FFiles: TArray<string>;
      /// <summary>Bibliotheks-Unit, die ein Projekt unter diesem Namen findet; '' ohne.</summary>
      FLibrary: string;
    end;
  private
    FProjectsOf: TFileProjectsFunc;
    /// <summary>Name groß → Dateien.</summary>
    FNames: TObjectDictionary<string, TNamedFiles>;
    /// <summary>Dateien des Ziels und der Projekte (KeyOf).</summary>
    FOwn: TDictionary<string, Boolean>;
    /// <summary>Eintrag zu AUnitName, bei Bedarf neu.</summary>
    function Named(const AUnitName: string): TNamedFiles;
    /// <summary>Projekte von AFileName; leer ohne.</summary>
    function ProjectsOf(const AFileName: string): TArray<Integer>;
    /// <summary>Die Dateien aus AFiles, die ein Projekt aus AProjects enthält.</summary>
    function InProjects(const AFiles: TArray<string>; const AProjects: TArray<Integer>): TArray<string>;
    /// <summary>Datei als Schlüssel: Schrägstriche angeglichen, Groß-/Kleinschreibung egal.</summary>
    class function KeyOf(const AFileName: string): string; static;
    /// <summary>Die AFromFile nächste Datei aus AFiles, unabhängig von deren Reihenfolge.</summary>
    class function Nearest(const AFiles: TArray<string>; const AFromFile: string): string; static;
  public
    /// <summary>Leere Sammlung; AProjectsOf nennt die Projekte einer Datei (nil: keine bekannt).</summary>
    constructor Create(const AProjectsOf: TFileProjectsFunc);
    destructor Destroy; override;
    /// <summary>Nimmt die Datei AFileName des Ziels oder eines Projekts mit der Unit AUnitName auf.</summary>
    procedure Add(const AUnitName, AFileName: string);
    /// <summary>Merkt AFileName als die Unit AUnitName, die ein Projekt über seine Suchpfade findet, obwohl eine
    /// gleichnamige zum Ziel gehört.</summary>
    procedure AddLibrary(const AUnitName, AFileName: string);
    /// <summary>Gibt es einen Unit-Namen mit mehreren Dateien? Sonst antwortet Choose immer ''.</summary>
    function Any: Boolean;
    /// <summary>Datei der Unit AUnitName, die AFromFile meint; '', wenn der Name eindeutig oder unbekannt ist.
    /// </summary>
    function Choose(const AUnitName, AFromFile: string): string;
    /// <summary>Choose als Methodenreferenz für TNameResolver.UnitChoice; nil ohne mehrdeutige Namen. Gilt, solange
    /// das Objekt lebt.</summary>
    function Choice: TUnitChoiceFunc;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  Atlas.Text.Arrays;

{ TSameNamedUnits }

constructor TSameNamedUnits.Create(const AProjectsOf: TFileProjectsFunc);
begin
  inherited Create;
  FProjectsOf := AProjectsOf;
  FNames := TObjectDictionary<string, TNamedFiles>.Create([doOwnsValues]);
  FOwn := TDictionary<string, Boolean>.Create;
end;

destructor TSameNamedUnits.Destroy;
begin
  FOwn.Free;
  FNames.Free;
  inherited;
end;

class function TSameNamedUnits.KeyOf(const AFileName: string): string;
begin
  Result := AnsiUpperCase(StringReplace(AFileName, '\', '/', [rfReplaceAll]));
end;

function TSameNamedUnits.Named(const AUnitName: string): TNamedFiles;
begin
  if not FNames.TryGetValue(UpperCase(AUnitName), Result) then
  begin
    Result := TNamedFiles.Create;
    FNames.Add(UpperCase(AUnitName), Result);
  end;
end;

procedure TSameNamedUnits.Add(const AUnitName, AFileName: string);
var
  mNamed: TNamedFiles;
begin
  FOwn.AddOrSetValue(KeyOf(AFileName), True);
  if not MatchText(ExtractFileExt(AFileName), ['.dpr', '.dpk', '.lpr', '.lpk']) then
  begin
    mNamed := Named(AUnitName);
    mNamed.FFiles := mNamed.FFiles + [AFileName];
  end;
end;

procedure TSameNamedUnits.AddLibrary(const AUnitName, AFileName: string);
begin
  Named(AUnitName).FLibrary := AFileName;
end;

/// <summary>Zahl der Dateien unter einem Namen: AFiles und ALibrary.</summary>
function CountOf(const AFiles: TArray<string>; const ALibrary: string): Integer;
begin
  Result := Length(AFiles) + Ord(ALibrary <> '');
end;

function TSameNamedUnits.Any: Boolean;
var
  mNamed: TNamedFiles;
begin
  for mNamed in FNames.Values do
  begin
    if CountOf(mNamed.FFiles, mNamed.FLibrary) > 1 then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TSameNamedUnits.ProjectsOf(const AFileName: string): TArray<Integer>;
begin
  Result := nil;
  if Assigned(FProjectsOf) then
  begin
    Result := FProjectsOf(AFileName);
  end;
end;

function TSameNamedUnits.InProjects(const AFiles: TArray<string>; const AProjects: TArray<Integer>): TArray<string>;
var
  mFile: string;
  mProject: Integer;
begin
  Result := nil;
  for mFile in AFiles do
  begin
    for mProject in ProjectsOf(mFile) do
    begin
      if TTextArrays.ContainsInteger(AProjects, mProject) then
      begin
        Result := Result + [mFile];
        Break;
      end;
    end;
  end;
end;

class function TSameNamedUnits.Nearest(const AFiles: TArray<string>; const AFromFile: string): string;
var
  mFrom, mParts: TArray<string>;
  mFile: string;
  mCommon, mBestCommon, mBestCount: Integer;
begin
  Result := '';
  mBestCommon := -1;
  mBestCount := 0;
  mFrom := KeyOf(AFromFile).Split(['/']);
  for mFile in AFiles do
  begin
    mParts := KeyOf(mFile).Split(['/']);
    mCommon := 0;
    while (mCommon < Min(High(mFrom), High(mParts))) and (mFrom[mCommon] = mParts[mCommon]) do
    begin
      Inc(mCommon);
    end;
    if (mCommon > mBestCommon) or ((mCommon = mBestCommon) and ((Length(mParts) < mBestCount) or
      ((Length(mParts) = mBestCount) and (CompareStr(KeyOf(mFile), KeyOf(Result)) < 0)))) then
    begin
      Result := mFile;
      mBestCommon := mCommon;
      mBestCount := Length(mParts);
    end;
  end;
end;

function TSameNamedUnits.Choose(const AUnitName, AFromFile: string): string;
var
  mNamed: TNamedFiles;
  mProjects: TArray<Integer>;
  mFiles, mOwn: TArray<string>;
  mIsOwn: Boolean;
begin
  if not FNames.TryGetValue(UpperCase(AUnitName), mNamed) or (CountOf(mNamed.FFiles, mNamed.FLibrary) < 2) then
  begin
    Exit('');
  end;
  mFiles := mNamed.FFiles;
  mIsOwn := FOwn.ContainsKey(KeyOf(AFromFile));
  mProjects := nil;
  if mIsOwn then
  begin
    mProjects := ProjectsOf(AFromFile);
    mOwn := InProjects(mFiles, mProjects);
    if mOwn <> nil then
    begin
      Exit(Nearest(mOwn, AFromFile));
    end;
  end;
  // Eine Bibliotheks-Unit und ein Projekt meinen nie eine Datei, die nur zufällig im selben Ordnerbaum liegt.
  if (mNamed.FLibrary <> '') and (not mIsOwn or (mProjects <> nil)) then
  begin
    Exit(mNamed.FLibrary);
  end;
  Result := Nearest(mFiles, AFromFile);
end;

function TSameNamedUnits.Choice: TUnitChoiceFunc;
begin
  Result := nil;
  if Any then
  begin
    Result :=
      function(const AUnitName, AFromFile: string): string
      begin
        Result := Choose(AUnitName, AFromFile);
      end;
  end;
end;

end.
