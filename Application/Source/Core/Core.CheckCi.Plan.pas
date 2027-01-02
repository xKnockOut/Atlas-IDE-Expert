/// <summary>Plan von --check-ci und check_ci aus den Änderungen seit einem Stand, ohne Prozesse.</summary>
/// <remarks>
/// Host-Rolle Core: Plan von --check-ci und check_ci (#3854) aus den Änderungen seit einem Stand, ohne Prozesse.
///
/// Welche Plugin-Packages geprüft werden und welche Treffer zählen, folgt Tools/Linux/Check-PluginPackages.sh
/// (betroffene_packages), damit das Ergebnis dem der CI-Jobs "pruefen (k/3)" gleicht:
///  - Dateien unter Packages/Atlas.IDE.&lt;Package&gt;/: das Package wird geprüft, es zählen nur Treffer in geänderten
///    Dateien; ändert sich atlas.json oder atlas-baseline.json des Packages, zählen dort alle Treffer.
///  - Doku, Changelog-Fragmente, Workflows, Markdown im Wurzelordner, Tools/ außer Tools/Linux/, die gemeinsamen
///    Quellen (Atlas.Common, Atlas.Text, Atlas.Windows, Atlas.Linux), Application und Tests: kein Plugin-Package.
///  - Alles andere: alle Packages, alle Treffer.
/// Welche Prüfskripte (Tools/Check-*) der Aufrufer danach noch ausführen soll, steht in der Tabelle
/// Tools/CI/check-ci.json: je Skript die Arten von Änderungen, nach denen es nötig ist (TCheckCiKind), dazu
/// Lösungshinweise je Regel. Erzeugte Dateien (#3855), die ein Pull Request nicht ändern darf, nennt
/// Tools/CI/generated-files.json (dieselbe Quelle wie Tools/Check-GeneratedUntouched.ps1 und get_generated_files).
/// </remarks>
unit Core.CheckCi.Plan;

interface

uses
  Atlas.Common.Localization.Texts,
  Atlas.Text.GeneratedFiles;

type
{$SCOPEDENUMS ON}
  /// <summary>Art einer Änderung, nach der ein Prüfskript nötig wird; Kennung in check-ci.json in Klammern.</summary>
  TCheckCiKind = (
    /// <summary>uses-Klausel einer Quelldatei geändert (uses).</summary>
    UsesClause,
    /// <summary>neue Unit (newUnit).</summary>
    NewUnit,
    /// <summary>Quelldatei .pas, .dpr, .dpk geändert (unit).</summary>
    SourceUnit,
    /// <summary>Datei unter Tests/ geändert (test).</summary>
    Test,
    /// <summary>Projektdatei .dproj, .groupproj, .dpk geändert (project).</summary>
    Project,
    /// <summary>Einstellung: schemas/atlas.schema.json oder Atlas.Common/Source/Configuration (setting).</summary>
    Setting,
    /// <summary>Baseline der Selbstprüfung geändert (baseline).</summary>
    Baseline,
    /// <summary>Formular .dfm oder .fmx geändert (form).</summary>
    Form);
{$SCOPEDENUMS OFF}
  TCheckCiKinds = set of TCheckCiKind;

  /// <summary>Eine geänderte Datei seit dem Vergleichsstand.</summary>
  TCheckCiChange = record
    /// <summary>Pfad relativ zur Wurzel des Repositorys, mit "/".</summary>
    Path: string;
    /// <summary>Unter diesem Pfad neu (git A, umbenannt, kopiert oder nicht versioniert).</summary>
    Added: Boolean;
    /// <summary>Gelöscht; zählt für die Packages, aber für kein Skript.</summary>
    Deleted: Boolean;
    /// <summary>uses-Klausel geändert (Quelldateien; TCheckCiPlan.SameUses).</summary>
    UsesChanged: Boolean;
  end;

  /// <summary>Alte Fassung einer geänderten Datei.</summary>
  TCheckCiOldText = record
    /// <summary>Pfad ab der Wurzel, mit "/".</summary>
    Path: string;
    /// <summary>Text mit Zeilenende LF, ohne BOM.</summary>
    Text: string;
  end;

  /// <summary>Welche Packages geprüft werden und welche Treffer zählen.</summary>
  TCheckCiScope = record
    /// <summary>Eine Änderung betrifft alle Packages: alle prüfen, alle Treffer zählen.</summary>
    All: Boolean;
    /// <summary>Mit All: die Datei, die alles betrifft.</summary>
    AllReason: string;
    /// <summary>Zu prüfende Packages in der Reihenfolge der bekannten.</summary>
    Packages: TArray<string>;
    /// <summary>Packages, in denen alle Treffer zählen (atlas.json bzw. atlas-baseline.json geändert).</summary>
    FullPackages: TArray<string>;
    /// <summary>Geänderte Pfade wie in TCheckCiChange.Path.</summary>
    Changed: TArray<string>;
    /// <summary>Darunter die Units der Plugin-Packages, die es noch gibt.</summary>
    Units: TArray<string>;
    /// <summary>Zählen in APackage alle Treffer?</summary>
    function CountsAll(const APackage: string): Boolean;
    /// <summary>Ist APath (wie TCheckCiChange.Path, Groß- und Kleinschreibung gleich) geändert?</summary>
    function IsChanged(const APath: string): Boolean;
    /// <summary>Geänderte Units von APackage, die unter den geprüften Dateien AChecked (Pfade wie in Changed) fehlen:
    /// Sie stehen in keiner Projektdatei, der Prüflauf hat sie nie gesehen.</summary>
    function Unchecked(const APackage: string; const AChecked: TArray<string>): TArray<string>;
  end;

  /// <summary>Ein noch auszuführendes Prüfskript und die Arten von Änderungen, die es verlangen.</summary>
  TCheckCiScript = record
    Script: string;
    Kinds: TCheckCiKinds;
    /// <summary>Aufruf ab der Wurzel des Repositorys, nach der Endung: pwsh für .ps1, python3 -I für .py (ohne Module
    /// aus dem Ordner des Skripts), sonst das Skript selbst.</summary>
    function Command: string;
  end;

  /// <summary>Eintrag der Tabelle check-ci.json.</summary>
  TCheckCiTableEntry = record
    Script: string;
    Kinds: TCheckCiKinds;
  end;

  /// <summary>Lösungshinweis zu einer Regel aus check-ci.json.</summary>
  TCheckCiHint = record
    Rule: string;
    Text: TAtlasText;
  end;

  /// <summary>Inhalt von Tools/CI/check-ci.json.</summary>
  TCheckCiTable = record
    Entries: TArray<TCheckCiTableEntry>;
    Hints: TArray<TCheckCiHint>;
    /// <summary>Hinweis zu ARule in der aktuellen Sprache; '' ohne Eintrag.</summary>
    function HintFor(const ARule: string): string;
  end;

  /// <summary>Geänderte erzeugte Datei laut Tools/CI/generated-files.json.</summary>
  TCheckCiGenerated = record
    /// <summary>Pfad relativ zur Wurzel des Repositorys, mit "/".</summary>
    Path: string;
    /// <summary>Skript, das die Datei schreibt (z. B. Tools/Update-ConfigDoc.ps1).</summary>
    Script: string;
    /// <summary>Gemischte Datei (README.md): von Hand gepflegt, geändert sind nur ihre erzeugten Zahlen.</summary>
    NumbersOnly: Boolean;
  end;

  TCheckCiPlan = class
  public const
    /// <summary>Tabelle der Prüfskripte relativ zur Wurzel des Repositorys.</summary>
    cTableFile = 'Tools/CI/check-ci.json';
    /// <summary>Liste der erzeugten Dateien relativ zur Wurzel des Repositorys.</summary>
    cGeneratedFile = TTextGeneratedFiles.cTableFile;
  public
    /// <summary>Packages und Zählweise wie Tools/Linux/Check-PluginPackages.sh --seit. AKnown: Plugin-Packages,
    /// die es gibt (bzw. die gewählt sind).</summary>
    class function Scope(const AChanges: TArray<TCheckCiChange>; const AKnown: TArray<string>): TCheckCiScope;
      static;
    /// <summary>Änderungen aus "git diff --name-status" (ANameStatus) und den nicht versionierten Dateien aus
    /// "git ls-files --others --exclude-standard" (AUntracked); UsesChanged setzt der Aufrufer (SameUses).</summary>
    class function ParseGit(const ANameStatus, AUntracked: string): TArray<TCheckCiChange>; static;
    /// <summary>Alte Fassungen der Dateien aus "git diff" mit vollem Kontext (--unified über die Länge jeder Datei,
    /// alter Pfad mit "a/"). Dateien ohne lesbaren Abschnitt (binär, Pfad in Anführungszeichen) fehlen.</summary>
    class function OldTexts(const ADiff: string): TArray<TCheckCiOldText>; static;
    /// <summary>Einträge aller uses-Klauseln von AText in Kleinschreibung, ohne Kommentare und ohne
    /// "in 'Pfad'".</summary>
    class function UsesOf(const AText: string): TArray<string>; static;
    /// <summary>Gleiche uses-Klauseln in beiden Fassungen einer Quelldatei?</summary>
    class function SameUses(const AOld, ANew: string): Boolean; static;
    /// <summary>Quelldatei, deren uses-Klausel zählt (.pas, .dpr, .dpk)?</summary>
    class function IsSource(const APath: string): Boolean; static;
    /// <summary>Arten einer Änderung (TCheckCiKind).</summary>
    class function KindsOf(const AChange: TCheckCiChange): TCheckCiKinds; static;
    /// <summary>Liest check-ci.json; löst eine Ausnahme bei ungültigem JSON oder unbekannter Art aus.</summary>
    class function ParseTable(const AJson: string): TCheckCiTable; static;
    /// <summary>Nötige Skripte in der Reihenfolge der Tabelle, je mit den Arten, die es verlangen.</summary>
    class function Scripts(const AChanges: TArray<TCheckCiChange>; const ATable: TCheckCiTable):
      TArray<TCheckCiScript>; static;
    /// <summary>Kennung einer Art wie in check-ci.json.</summary>
    class function KindName(AKind: TCheckCiKind): string; static;
    /// <summary>Inhalt von generated-files.json; löst bei ungültigem JSON oder unvollständigem Eintrag eine
    /// EArgumentException aus.</summary>
    class function ParseGenerated(const AJson: string): TTextGeneratedTable; static;
    /// <summary>Die Pfade aus AChanged, die auf einen Eintrag passen (* steht für beliebig viele Zeichen, auch
    /// "/", wie in einer Git-Pfadangabe), je mit dem Skript des Eintrags; Reihenfolge wie AChanged.</summary>
    class function GeneratedChanged(const AChanged: TArray<string>; const AEntries: TArray<TTextGeneratedFile>):
      TArray<TCheckCiGenerated>; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.JSON;

type
{$SCOPEDENUMS ON}
  TCheckCiPlanText = (UnknownKind, Malformed, MalformedGenerated);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TCheckCiPlanText] of TAtlasText = (
    (De: '%s: unbekannte Art "%s"'; En: '%s: unknown kind "%s"'),
    (De: '%s: Objekt mit "scripts" (je "script" und "when") erwartet';
    En: '%s: object with "scripts" (each with "script" and "when") expected'),
    (De: '%s: Objekt mit "files" (je "path" und "script") und "mixed" (dazu "numbersIn") erwartet';
    En: '%s: object with "files" (each with "path" and "script") and "mixed" (plus "numbersIn") expected'));

  cKindNames: array[TCheckCiKind] of string = ('uses', 'newUnit', 'unit', 'test', 'project', 'setting', 'baseline',
    'form');

  /// <summary>Pfadanfänge, die kein Plugin-Package betreffen (Check-PluginPackages.sh).</summary>
  cNeutralPrefixes: array[0..9] of string = ('docs/', 'changelog.d/', '.github/', 'Packages/Atlas.Common/',
    'Packages/Atlas.Text/', 'Packages/Atlas.Windows/', 'Packages/Atlas.Linux/', 'Application/', 'Tests/', 'Tools/');

  cPluginPrefix = 'Packages/Atlas.IDE.';

{ TCheckCiScope }

function Contains(const AList: TArray<string>; const AValue: string): Boolean;
var
  mItem: string;
begin
  Result := False;
  for mItem in AList do
  begin
    if mItem = AValue then
    begin
      Exit(True);
    end;
  end;
end;

function TCheckCiScope.CountsAll(const APackage: string): Boolean;
begin
  Result := All or Contains(FullPackages, APackage);
end;

function TCheckCiScope.IsChanged(const APath: string): Boolean;
begin
  // Die Projektdatei darf den Namen anders schreiben als git, sonst gälte ein Treffer als fremd.
  Result := IndexText(APath, Changed) >= 0;
end;

function TCheckCiScope.Unchecked(const APackage: string; const AChecked: TArray<string>): TArray<string>;
var
  mUnit: string;
begin
  Result := nil;
  for mUnit in Units do
  begin
    if mUnit.StartsWith('Packages/' + APackage + '/') and (IndexText(mUnit, AChecked) < 0) then
    begin
      Result := Result + [mUnit];
    end;
  end;
end;

{ TCheckCiScript }

function TCheckCiScript.Command: string;
begin
  Result := Script;
  if Script.EndsWith('.ps1', True) then
  begin
    Result := 'pwsh ' + Script;
  end
  else if Script.EndsWith('.py', True) then
  begin
    Result := 'python3 -I ' + Script;
  end;
end;

{ TCheckCiTable }

function TCheckCiTable.HintFor(const ARule: string): string;
var
  mHint: TCheckCiHint;
begin
  Result := '';
  for mHint in Hints do
  begin
    if mHint.Rule = ARule then
    begin
      Exit(mHint.Text.Text);
    end;
  end;
end;

{ TCheckCiPlan }

/// <summary>Betrifft APath kein Plugin-Package? Tools/Linux zählt wie unbekannt (alle Packages).</summary>
function IsNeutral(const APath: string): Boolean;
var
  mPrefix: string;
begin
  if APath.StartsWith('Tools/Linux/') then
  begin
    Exit(False);
  end;
  if (Pos('/', APath) = 0) and APath.EndsWith('.md', True) then
  begin
    Exit(True);
  end;
  for mPrefix in cNeutralPrefixes do
  begin
    if APath.StartsWith(mPrefix) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Package eines Pfads unter Packages/Atlas.IDE.*; '' sonst.</summary>
function PluginPackageOf(const APath: string): string;
var
  mEnd: Integer;
begin
  Result := '';
  if APath.StartsWith(cPluginPrefix) then
  begin
    mEnd := Pos('/', APath, Length('Packages/') + 1);
    if mEnd > 0 then
    begin
      Result := Copy(APath, Length('Packages/') + 1, mEnd - Length('Packages/') - 1);
    end;
  end;
end;

/// <summary>Betrifft APath die Konfiguration des Packages (alle Treffer zählen)?</summary>
function IsPackageConfig(const APath, APackage: string): Boolean;
begin
  Result := (APath = 'Packages/' + APackage + '/atlas.json') or
    (APath = 'Packages/' + APackage + '/atlas-baseline.json');
end;

class function TCheckCiPlan.Scope(const AChanges: TArray<TCheckCiChange>; const AKnown: TArray<string>):
  TCheckCiScope;
var
  mChange: TCheckCiChange;
  mPackage: string;
  mMarked: TArray<string>;
begin
  Result := Default(TCheckCiScope);
  mMarked := nil;
  for mChange in AChanges do
  begin
    Result.Changed := Result.Changed + [mChange.Path];
    mPackage := PluginPackageOf(mChange.Path);
    if mPackage <> '' then
    begin
      mMarked := mMarked + [mPackage];
      if IsPackageConfig(mChange.Path, mPackage) then
      begin
        Result.FullPackages := Result.FullPackages + [mPackage];
      end;
      if not mChange.Deleted and mChange.Path.EndsWith('.pas', True) then
      begin
        Result.Units := Result.Units + [mChange.Path];
      end;
    end
    else if not IsNeutral(mChange.Path) and not Result.All then
    begin
      Result.All := True;
      Result.AllReason := mChange.Path;
    end;
  end;
  for mPackage in AKnown do
  begin
    if Result.All or Contains(mMarked, mPackage) then
    begin
      Result.Packages := Result.Packages + [mPackage];
    end;
  end;
end;

/// <summary>Ende des Kommentars bzw. der Zeichenkette, die bei AIndex beginnt; '' ohne.</summary>
function CommentEndAt(const AText: string; AIndex: Integer): string;
begin
  Result := '';
  if Copy(AText, AIndex, 2) = '//' then
  begin
    Result := #10;
  end
  else if Copy(AText, AIndex, 2) = '(*' then
  begin
    Result := '*)';
  end
  else if AText[AIndex] = '{' then
  begin
    Result := '}';
  end
  else if AText[AIndex] = '''' then
  begin
    Result := '''';
  end;
end;

/// <summary>Text ohne Kommentare und Zeichenketten (je durch ein Leerzeichen ersetzt).</summary>
function WithoutComments(const AText: string): string;
var
  mIndex: Integer;
  mBuilder: TStringBuilder;
  mEnd: string;
begin
  mBuilder := TStringBuilder.Create;
  try
    mIndex := 1;
    while mIndex <= Length(AText) do
    begin
      mEnd := CommentEndAt(AText, mIndex);
      if mEnd = '' then
      begin
        mBuilder.Append(AText[mIndex]);
        Inc(mIndex);
        Continue;
      end;
      mIndex := Pos(mEnd, AText, mIndex + 1);
      if mIndex = 0 then
      begin
        Break;
      end;
      mIndex := mIndex + Length(mEnd);
      mBuilder.Append(' ');
    end;
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

class function TCheckCiPlan.UsesOf(const AText: string): TArray<string>;
var
  mWord: string;
  mInUses: Boolean;
begin
  Result := nil;
  mInUses := False;
  for mWord in WithoutComments(AText).Replace(',', ' , ').Replace(';', ' ; ').Split([' ', #9, #10, #13],
    TStringSplitOptions.ExcludeEmpty) do
  begin
    if SameText(mWord, 'uses') then
    begin
      mInUses := True;
    end
    else if mWord = ';' then
    begin
      mInUses := False;
    end
    else if mInUses and (mWord <> ',') and not SameText(mWord, 'in') then
    begin
      Result := Result + [LowerCase(mWord)];
    end;
  end;
end;

class function TCheckCiPlan.SameUses(const AOld, ANew: string): Boolean;
var
  mOld, mNew: TArray<string>;
  mIndex: Integer;
begin
  mOld := UsesOf(AOld);
  mNew := UsesOf(ANew);
  Result := Length(mOld) = Length(mNew);
  for mIndex := 0 to High(mOld) do
  begin
    Result := Result and (mOld[mIndex] = mNew[mIndex]);
  end;
end;

/// <summary>Eine Zeile aus "git diff --name-status": Status, Tab, Pfad (bei R/C: alter und neuer Pfad).</summary>
function ChangeOfStatusLine(const ALine: string; out AChange: TCheckCiChange): Boolean;
var
  mParts: TArray<string>;
begin
  AChange := Default(TCheckCiChange);
  mParts := ALine.Split([#9]);
  Result := (Length(mParts) >= 2) and (mParts[0] <> '');
  if Result then
  begin
    AChange.Path := mParts[High(mParts)];
    // R und C: Unter dem neuen Pfad gibt es die Datei erst jetzt.
    AChange.Added := CharInSet(mParts[0][1], ['A', 'C', 'R']);
    AChange.Deleted := mParts[0][1] = 'D';
  end;
end;

class function TCheckCiPlan.ParseGit(const ANameStatus, AUntracked: string): TArray<TCheckCiChange>;
var
  mLine: string;
  mChange: TCheckCiChange;
begin
  Result := nil;
  for mLine in ANameStatus.Replace(#13, '').Split([#10]) do
  begin
    if ChangeOfStatusLine(mLine, mChange) then
    begin
      Result := Result + [mChange];
    end;
  end;
  for mLine in AUntracked.Replace(#13, '').Split([#10]) do
  begin
    if Trim(mLine) <> '' then
    begin
      mChange := Default(TCheckCiChange);
      mChange.Path := Trim(mLine);
      mChange.Added := True;
      Result := Result + [mChange];
    end;
  end;
end;

function HasExtension(const APath: string; const AExtensions: array of string): Boolean;
var
  mExtension: string;
begin
  Result := False;
  for mExtension in AExtensions do
  begin
    if APath.EndsWith(mExtension, True) then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>Arten nach dem Pfad allein.</summary>
function PathKinds(const APath: string): TCheckCiKinds;
var
  mName: string;
begin
  Result := [];
  mName := ExtractFileName(APath.Replace('/', PathDelim));
  if HasExtension(APath, ['.pas', '.dpr', '.dpk']) then
  begin
    Include(Result, TCheckCiKind.SourceUnit);
  end;
  if APath.StartsWith('Tests/') then
  begin
    Include(Result, TCheckCiKind.Test);
  end;
  if HasExtension(APath, ['.dproj', '.groupproj', '.dpk']) then
  begin
    Include(Result, TCheckCiKind.Project);
  end;
  if (APath = 'schemas/atlas.schema.json') or APath.StartsWith('Packages/Atlas.Common/Source/Configuration/') then
  begin
    Include(Result, TCheckCiKind.Setting);
  end;
  if mName.StartsWith('atlas-baseline') or (mName = 'atlas-duplicates.json') then
  begin
    Include(Result, TCheckCiKind.Baseline);
  end;
  if HasExtension(APath, ['.dfm', '.fmx']) then
  begin
    Include(Result, TCheckCiKind.Form);
  end;
end;

/// <summary>Zeilenzahl aus einem Teil des Abschnittskopfs von "git diff" ("-1,20", "+1"): ohne Komma eine.</summary>
function HunkLines(const APart: string): Integer;
var
  mComma: Integer;
begin
  Result := 1;
  mComma := Pos(',', APart);
  if mComma > 0 then
  begin
    Result := StrToIntDef(Copy(APart, mComma + 1, MaxInt), 0);
  end;
end;

/// <summary>Liest ab ALines[AIndex] (Kopf "@@ -1,n +1,m @@") die alten Zeilen; AIndex steht danach auf der letzten
/// Zeile des Abschnitts.</summary>
function OldTextOf(const ALines: TArray<string>; var AIndex: Integer): string;
var
  mParts: TArray<string>;
  mText: TStringBuilder;
  mOld, mNew: Integer;
  mKind: Char;
  mLine: string;
begin
  mParts := ALines[AIndex].Split([' ']);
  mOld := 0;
  mNew := 0;
  if Length(mParts) > 2 then
  begin
    mOld := HunkLines(mParts[1]);
    mNew := HunkLines(mParts[2]);
  end;
  mText := TStringBuilder.Create;
  try
    while ((mOld > 0) or (mNew > 0)) and (AIndex < High(ALines)) do
    begin
      Inc(AIndex);
      // Mit diff.suppressBlankEmpty steht für eine leere gemeinsame Zeile gar kein Zeichen.
      mLine := ALines[AIndex] + ' ';
      mKind := mLine[1];
      if CharInSet(mKind, ['-', ' ']) then
      begin
        mText.Append(Copy(ALines[AIndex], 2, MaxInt)).Append(#10);
        Dec(mOld);
      end;
      if CharInSet(mKind, ['+', ' ']) then
      begin
        Dec(mNew);
      end;
    end;
    Result := mText.ToString.TrimLeft([#$FEFF]);
  finally
    mText.Free;
  end;
end;

class function TCheckCiPlan.OldTexts(const ADiff: string): TArray<TCheckCiOldText>;
const
  cOldFile = '--- a/';
var
  mLines: TArray<string>;
  mText: TCheckCiOldText;
  mIndex: Integer;
begin
  Result := nil;
  mLines := ADiff.Split([#10]);
  mText := Default(TCheckCiOldText);
  mIndex := 0;
  while mIndex <= High(mLines) do
  begin
    if mLines[mIndex].StartsWith(cOldFile) then
    begin
      // Hinter einen Pfad mit Leerzeichen setzt git einen Tabulator.
      mText.Path := Copy(mLines[mIndex], Length(cOldFile) + 1, MaxInt).TrimRight([#9, #13]);
    end
    else if mLines[mIndex].StartsWith('@@ ') and (mText.Path <> '') then
    begin
      mText.Text := OldTextOf(mLines, mIndex);
      Result := Result + [mText];
      mText := Default(TCheckCiOldText);
    end;
    Inc(mIndex);
  end;
end;

class function TCheckCiPlan.IsSource(const APath: string): Boolean;
begin
  Result := HasExtension(APath, ['.pas', '.dpr', '.dpk']);
end;

class function TCheckCiPlan.KindsOf(const AChange: TCheckCiChange): TCheckCiKinds;
begin
  if AChange.Deleted then
  begin
    Exit([]);
  end;
  Result := PathKinds(AChange.Path);
  if AChange.UsesChanged and (TCheckCiKind.SourceUnit in Result) then
  begin
    Include(Result, TCheckCiKind.UsesClause);
  end;
  if AChange.Added and AChange.Path.EndsWith('.pas', True) then
  begin
    Include(Result, TCheckCiKind.NewUnit);
  end;
end;

class function TCheckCiPlan.KindName(AKind: TCheckCiKind): string;
begin
  Result := cKindNames[AKind];
end;

function KindOfName(const AName: string): TCheckCiKind;
var
  mKind: TCheckCiKind;
begin
  for mKind := Low(TCheckCiKind) to High(TCheckCiKind) do
  begin
    if cKindNames[mKind] = AName then
    begin
      Exit(mKind);
    end;
  end;
  raise EArgumentException.Create(cTexts[TCheckCiPlanText.UnknownKind].Fmt([string(TCheckCiPlan.cTableFile),
    AName]));
end;

/// <summary>Ausnahme für eine Tabelle ohne die erwartete Form.</summary>
procedure RaiseMalformed;
var
  mFile: string;
begin
  mFile := TCheckCiPlan.cTableFile;
  raise EArgumentException.Create(cTexts[TCheckCiPlanText.Malformed].Fmt([mFile]));
end;

function EntryOf(AItem: TJSONObject): TCheckCiTableEntry;
var
  mKinds: TJSONArray;
  mKind: TJSONValue;
begin
  Result := Default(TCheckCiTableEntry);
  if (AItem = nil) or not AItem.TryGetValue<string>('script', Result.Script)
    or not AItem.TryGetValue<TJSONArray>('when', mKinds) then
  begin
    RaiseMalformed;
  end;
  for mKind in mKinds do
  begin
    Include(Result.Kinds, KindOfName(mKind.Value));
  end;
end;

function HintsOf(AHints: TJSONObject): TArray<TCheckCiHint>;
var
  mPair: TJSONPair;
  mHint: TCheckCiHint;
begin
  Result := nil;
  if AHints = nil then
  begin
    Exit;
  end;
  for mPair in AHints do
  begin
    mHint := Default(TCheckCiHint);
    mHint.Rule := mPair.JsonString.Value;
    if mPair.JsonValue is TJSONObject then
    begin
      TJSONObject(mPair.JsonValue).TryGetValue<string>('de', mHint.Text.De);
      TJSONObject(mPair.JsonValue).TryGetValue<string>('en', mHint.Text.En);
    end;
    Result := Result + [mHint];
  end;
end;

class function TCheckCiPlan.ParseTable(const AJson: string): TCheckCiTable;
var
  mRoot: TJSONValue;
  mScripts: TJSONArray;
  mItem: TJSONValue;
begin
  Result := Default(TCheckCiTable);
  mRoot := TJSONObject.ParseJSONValue(AJson);
  try
    if not (mRoot is TJSONObject) or not TJSONObject(mRoot).TryGetValue<TJSONArray>('scripts', mScripts) then
    begin
      RaiseMalformed;
    end;
    for mItem in mScripts do
    begin
      if not (mItem is TJSONObject) then
      begin
        RaiseMalformed;
      end;
      Result.Entries := Result.Entries + [EntryOf(TJSONObject(mItem))];
    end;
    Result.Hints := HintsOf(TJSONObject(mRoot).GetValue('hints') as TJSONObject);
  finally
    mRoot.Free;
  end;
end;

class function TCheckCiPlan.Scripts(const AChanges: TArray<TCheckCiChange>; const ATable: TCheckCiTable):
  TArray<TCheckCiScript>;
var
  mKinds: TCheckCiKinds;
  mChange: TCheckCiChange;
  mEntry: TCheckCiTableEntry;
  mScript: TCheckCiScript;
begin
  mKinds := [];
  for mChange in AChanges do
  begin
    mKinds := mKinds + KindsOf(mChange);
  end;
  Result := nil;
  for mEntry in ATable.Entries do
  begin
    if mEntry.Kinds * mKinds <> [] then
    begin
      mScript.Script := mEntry.Script;
      mScript.Kinds := mEntry.Kinds * mKinds;
      Result := Result + [mScript];
    end;
  end;
end;

class function TCheckCiPlan.ParseGenerated(const AJson: string): TTextGeneratedTable;
var
  mFile: string;
begin
  if not TTextGeneratedFiles.TryParse(AJson, Result) then
  begin
    mFile := cGeneratedFile;
    raise EArgumentException.Create(cTexts[TCheckCiPlanText.MalformedGenerated].Fmt([mFile]));
  end;
end;

class function TCheckCiPlan.GeneratedChanged(const AChanged: TArray<string>;
  const AEntries: TArray<TTextGeneratedFile>): TArray<TCheckCiGenerated>;
var
  mPath: string;
  mEntry: TTextGeneratedFile;
  mFile: TCheckCiGenerated;
begin
  Result := nil;
  for mPath in AChanged do
  begin
    if TTextGeneratedFiles.Find(AEntries, mPath, mEntry) then
    begin
      mFile := Default(TCheckCiGenerated);
      mFile.Path := mEntry.Path;
      mFile.Script := mEntry.Script;
      Result := Result + [mFile];
    end;
  end;
end;

initialization
  TAtlasTextTables.Add('Core.CheckCi.Plan', cTexts);

end.
