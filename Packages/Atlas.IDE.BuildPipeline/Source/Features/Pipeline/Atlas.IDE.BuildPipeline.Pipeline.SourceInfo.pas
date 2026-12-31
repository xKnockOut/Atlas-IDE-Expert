/// <summary>Angaben zum Quelltextstand als Include-Datei (Commit, Branch, Datum, Konfiguration …), ohne VCL und Open
/// Tools API.</summary>
/// <remarks>
/// Angaben zum Quelltextstand als Include-Datei (#2628, #532), ohne VCL und Open Tools API: Vor dem Bauen schreibt die
/// Build-Pipeline eine Datei mit Konstanten (Commit, Branch, geänderte Dateien, Datum, Konfiguration, Plattform), die
/// das Programm mit {$I Projekt.BuildInfo.inc} einbindet, etwa für „Über“-Dialog und Absturzbericht. Wie die Werte zum
/// Stand kommen und wo die Datei liegt, reicht die IDE-Schicht herein (Hosting:
/// Atlas.IDE.BuildPipeline.Pipeline.Hosting.SourceInfo); hier liegen Text, Entscheidung und Ablauf, testbar mit
/// gefälschter Platte.
/// - Schalter build.sourceInfo (aus), Datei build.sourceInfo.file (Vorgabe &lt;Projekt&gt;.BuildInfo.inc neben der
///   .dproj).
/// - Make schreibt nur bei geändertem Stand (die Datei ändert sich sonst nicht, der Compiler übersetzt nicht unnötig
///   neu), Build immer, damit das Datum stimmt.
/// - Nur eigene Builds des Benutzers: nicht für Hintergrundprüfungen (#548), Syntaxprüfung, Clean und nicht für
///   Aufträge (RequestedBy &lt;&gt; '').
/// - build.sourceInfo.versionKey: Name eines Schlüssels der Versionsinformationen (etwa Comments); er trägt für den
///   Build „Branch Commit“ und wird nach dem Build wieder auf den alten Wert gesetzt.
/// - build.sourceInfo.incrementBuild: Die Build-Nummer der Versionsinformationen (VerInfo_Build) steigt vor jedem Build
///   um eins; sie bleibt (die Projektdatei muss gespeichert werden).
/// - Der Teilnehmer bricht nie ab.</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.SourceInfo;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Build.Events;

type
  /// <summary>Stand des Quelltexts, aus der Projekt-Zusammenfassung zusammengesetzt.</summary>
  TAtlasSourceInfoValues = record
    /// <summary>"git", "svn" oder '' (keine Versionsverwaltung).</summary>
    Vcs: string;
    /// <summary>Git: kurzer Commit; SVN: Revision; sonst ''.</summary>
    Commit: string;
    Branch: string;
    /// <summary>Es gibt geänderte oder neue Dateien.</summary>
    Dirty: Boolean;
    /// <summary>Zeitpunkt des Builds, fertig formatiert.</summary>
    Date: string;
    Configuration: string;
    Platform: string;
  end;

  TAtlasSourceInfoSettings = record
    /// <summary>build.sourceInfo.</summary>
    Enabled: Boolean;
    /// <summary>build.sourceInfo.file; '' = Vorgabe.</summary>
    FileName: string;
    /// <summary>build.sourceInfo.versionKey; '' = nicht setzen.</summary>
    VersionKey: string;
    /// <summary>build.sourceInfo.incrementBuild.</summary>
    Increment: Boolean;
  end;

  TAtlasSourceInfoSettingsFunc = reference to function(const AProject: TAtlasCompileProject): TAtlasSourceInfoSettings;
  /// <summary>Stand für AProject; False, wenn er nicht zu bestimmen ist (kein Eintrag, kein Build davon).</summary>
  TAtlasSourceInfoValuesFunc = reference to function(const AProject: TAtlasCompileProject;
    out AValues: TAtlasSourceInfoValues): Boolean;
  TAtlasSourceInfoReadFileFunc = reference to function(const AFileName: string): string;
  TAtlasSourceInfoWriteFileProc = reference to procedure(const AFileName, AText: string);
  TAtlasSourceInfoReadOptionFunc = reference to function(const AProject, AName: string): string;
  TAtlasSourceInfoWriteOptionProc = reference to procedure(const AProject, AName, AValue: string);

  /// <summary>Platte und Projektoptionen, von der IDE-Schicht hereingereicht.</summary>
  TAtlasSourceInfoIo = record
    /// <summary>Inhalt der Datei; '' ohne.</summary>
    ReadFile: TAtlasSourceInfoReadFileFunc;
    WriteFile: TAtlasSourceInfoWriteFileProc;
    /// <summary>Option (VerInfo_Keys, VerInfo_Build) der aktiven Konfiguration; '' ohne.</summary>
    ReadOption: TAtlasSourceInfoReadOptionFunc;
    WriteOption: TAtlasSourceInfoWriteOptionProc;
  end;

  TAtlasSourceInfo = class
  public const
    cHeader = 'Erzeugt von Atlas vor dem Build - nicht von Hand aendern.'; // german-ok Kopf der erzeugten Datei
    cDateMarker = '// Stand: ';
    cDateConstant = 'cBuildDate';
    cKeysOption = 'VerInfo_Keys';
    cBuildOption = 'VerInfo_Build';
    cLineBreak = #13#10;
  public
    /// <summary>Inhalt der Include-Datei für AValues.</summary>
    class function Text(const AValues: TAtlasSourceInfoValues): string; static;
    /// <summary>Muss die Datei neu geschrieben werden? Fehlt sie oder hat sie anderen Inhalt: ja; nur das Datum
    /// anders: bei Build ja, bei Make nein.</summary>
    class function NeedsWrite(const AOld, ANew: string; AKind: TAtlasCompileKind): Boolean; static;
    /// <summary>Pfad der Datei: ASetting (relativ zum Ordner des Projekts oder vollständig), leer = Vorgabe.
    /// </summary>
    class function FileNameFor(const AProject, ASetting: string): string; static;
    /// <summary>Wert für den Versionsschlüssel: „Branch Commit“, mit „ *“ bei geänderten Dateien; '' ohne Stand.
    /// </summary>
    class function KeyValue(const AValues: TAtlasSourceInfoValues): string; static;
    /// <summary>AKeys (VerInfo_Keys: Schlüssel=Wert;…) mit AKey = AValue; ein vorhandener Schlüssel (Groß-/
    /// Kleinschreibung egal) wird ersetzt, sonst angehängt.</summary>
    class function WithKey(const AKeys, AKey, AValue: string): string; static;
    /// <summary>Kommt der Lauf in Frage? Eingeschaltet, Make oder Build, keine Hintergrundprüfung, kein Auftrag.
    /// </summary>
    class function Applies(const ASettings: TAtlasSourceInfoSettings; const AProject: TAtlasCompileProject): Boolean;
      static;
  end;

  TAtlasSourceInfoParticipant = class(TAtlasCompileParticipant)
  private
    FSettings: TAtlasSourceInfoSettingsFunc;
    FValues: TAtlasSourceInfoValuesFunc;
    FIo: TAtlasSourceInfoIo;
    /// <summary>Alter Wert von VerInfo_Keys je Projekt, solange der Versionsschlüssel gesetzt ist.</summary>
    FSavedKeys: TDictionary<string, string>;
    /// <summary>Schreibt die Include-Datei mit AValues, aber nur, wenn sich ihr Inhalt ändern muss.</summary>
    procedure WriteFile(const AProject: TAtlasCompileProject; const ASettings: TAtlasSourceInfoSettings;
      const AValues: TAtlasSourceInfoValues);
    /// <summary>Trägt den Stand unter dem Versionsschlüssel in VerInfo_Keys ein und merkt den alten Wert; ohne
    /// Schlüssel oder Wert nichts.</summary>
    procedure SetKey(const AProject: TAtlasCompileProject; const ASettings: TAtlasSourceInfoSettings;
      const AValues: TAtlasSourceInfoValues);
    /// <summary>Erhöht die Build-Nummer in den Projektoptionen von AProject um eins.</summary>
    procedure RaiseBuild(const AProject: TAtlasCompileProject);
  public
    /// <summary>ASettings und AValues liefern Einstellungen und Werte je Build, AIo liest und schreibt Datei und
    /// Projektoptionen.</summary>
    constructor Create(const ASettings: TAtlasSourceInfoSettingsFunc; const AValues: TAtlasSourceInfoValuesFunc;
      const AIo: TAtlasSourceInfoIo);
    destructor Destroy; override;
    function CancelCompile(const AProject: TAtlasCompileProject; out AReason: string): Boolean; override;
    procedure ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean;
      ADurationMs: Int64); override;
  end;

implementation

uses
  System.Classes,
  Atlas.Plugin.Build.SourceInfoProject;

const
  cConstants = 'const';
  cTrue = 'True';
  cFalse = 'False';

function Quoted(const AText: string): string;
begin
  Result := '''' + AText.Replace('''', '''''') + '''';
end;

function BoolText(AValue: Boolean): string;
begin
  if AValue then
  begin
    Result := cTrue;
  end
  else
  begin
    Result := cFalse;
  end;
end;

/// <summary>AText ohne die Datumszeile.</summary>
function WithoutDate(const AText: string): string;
var
  mLines: TStringList;
  mLine: string;
  mIndex: Integer;
begin
  mLines := TStringList.Create;
  try
    mLines.Text := AText;
    for mIndex := mLines.Count - 1 downto 0 do
    begin
      mLine := mLines[mIndex];
      if mLine.StartsWith(TAtlasSourceInfo.cDateMarker) or mLine.Contains(TAtlasSourceInfo.cDateConstant + ' =') then
      begin
        mLines.Delete(mIndex);
      end;
    end;
    Result := mLines.Text;
  finally
    mLines.Free;
  end;
end;

{ TAtlasSourceInfo }

class function TAtlasSourceInfo.Text(const AValues: TAtlasSourceInfoValues): string;
const
  cLine = '  %s = %s;';
var
  mLines: TArray<string>;
begin
  mLines := [
    '// ' + cHeader,
    cDateMarker + AValues.Date,
    cConstants,
    Format(cLine, ['cBuildVcs', Quoted(AValues.Vcs)]),
    Format(cLine, ['cBuildCommit', Quoted(AValues.Commit)]),
    Format(cLine, ['cBuildBranch', Quoted(AValues.Branch)]),
    Format(cLine, ['cBuildDirty', BoolText(AValues.Dirty)]),
    Format(cLine, [cDateConstant, Quoted(AValues.Date)]),
    Format(cLine, ['cBuildConfig', Quoted(AValues.Configuration)]),
    Format(cLine, ['cBuildPlatform', Quoted(AValues.Platform)])];
  Result := string.Join(cLineBreak, mLines) + cLineBreak;
end;

class function TAtlasSourceInfo.NeedsWrite(const AOld, ANew: string; AKind: TAtlasCompileKind): Boolean;
begin
  if AOld = ANew then
  begin
    Exit(False);
  end;
  if AKind = TAtlasCompileKind.Build then
  begin
    Exit(True);
  end;
  Result := WithoutDate(AOld) <> WithoutDate(ANew);
end;

class function TAtlasSourceInfo.FileNameFor(const AProject, ASetting: string): string;
begin
  Result := TAtlasSourceInfoProjects.FileNameFor(AProject, ASetting);
end;

class function TAtlasSourceInfo.KeyValue(const AValues: TAtlasSourceInfoValues): string;
begin
  Result := Trim(AValues.Branch + ' ' + AValues.Commit);
  if (Result <> '') and AValues.Dirty then
  begin
    Result := Result + ' *';
  end;
end;

class function TAtlasSourceInfo.WithKey(const AKeys, AKey, AValue: string): string;
var
  mParts: TArray<string>;
  mIndex: Integer;
  mFound: Boolean;
begin
  mParts := AKeys.Split([';'], TStringSplitOptions.ExcludeEmpty);
  mFound := False;
  for mIndex := 0 to High(mParts) do
  begin
    if mParts[mIndex].StartsWith(AKey + '=', True) then
    begin
      mParts[mIndex] := Copy(mParts[mIndex], 1, Length(AKey)) + '=' + AValue;
      mFound := True;
    end;
  end;
  if not mFound then
  begin
    mParts := mParts + [AKey + '=' + AValue];
  end;
  Result := string.Join(';', mParts);
end;

class function TAtlasSourceInfo.Applies(const ASettings: TAtlasSourceInfoSettings;
  const AProject: TAtlasCompileProject): Boolean;
begin
  Result := ASettings.Enabled and not AProject.Background and (AProject.RequestedBy = '') and
    (AProject.Kind in [TAtlasCompileKind.Make, TAtlasCompileKind.Build]);
end;

{ TAtlasSourceInfoParticipant }

constructor TAtlasSourceInfoParticipant.Create(const ASettings: TAtlasSourceInfoSettingsFunc;
  const AValues: TAtlasSourceInfoValuesFunc; const AIo: TAtlasSourceInfoIo);
begin
  inherited Create;
  FSettings := ASettings;
  FValues := AValues;
  FIo := AIo;
  FSavedKeys := TDictionary<string, string>.Create;
end;

destructor TAtlasSourceInfoParticipant.Destroy;
begin
  FSavedKeys.Free;
  inherited Destroy;
end;

procedure TAtlasSourceInfoParticipant.WriteFile(const AProject: TAtlasCompileProject;
  const ASettings: TAtlasSourceInfoSettings; const AValues: TAtlasSourceInfoValues);
var
  mFileName: string;
  mText: string;
begin
  mFileName := TAtlasSourceInfo.FileNameFor(AProject.FileName, ASettings.FileName);
  mText := TAtlasSourceInfo.Text(AValues);
  if TAtlasSourceInfo.NeedsWrite(FIo.ReadFile(mFileName), mText, AProject.Kind) then
  begin
    FIo.WriteFile(mFileName, mText);
  end;
end;

procedure TAtlasSourceInfoParticipant.SetKey(const AProject: TAtlasCompileProject;
  const ASettings: TAtlasSourceInfoSettings; const AValues: TAtlasSourceInfoValues);
var
  mOld: string;
  mValue: string;
begin
  mValue := TAtlasSourceInfo.KeyValue(AValues);
  if (ASettings.VersionKey = '') or (mValue = '') then
  begin
    Exit;
  end;
  mOld := FIo.ReadOption(AProject.FileName, TAtlasSourceInfo.cKeysOption);
  FSavedKeys.AddOrSetValue(AProject.FileName, mOld);
  FIo.WriteOption(AProject.FileName, TAtlasSourceInfo.cKeysOption,
    TAtlasSourceInfo.WithKey(mOld, ASettings.VersionKey, mValue));
end;

procedure TAtlasSourceInfoParticipant.RaiseBuild(const AProject: TAtlasCompileProject);
var
  mNumber: Integer;
begin
  mNumber := StrToIntDef(Trim(FIo.ReadOption(AProject.FileName, TAtlasSourceInfo.cBuildOption)), 0);
  FIo.WriteOption(AProject.FileName, TAtlasSourceInfo.cBuildOption, IntToStr(mNumber + 1));
end;

function TAtlasSourceInfoParticipant.CancelCompile(const AProject: TAtlasCompileProject; out AReason: string): Boolean;
var
  mSettings: TAtlasSourceInfoSettings;
  mValues: TAtlasSourceInfoValues;
begin
  AReason := '';
  Result := False;
  mSettings := FSettings(AProject);
  if not TAtlasSourceInfo.Applies(mSettings, AProject) then
  begin
    Exit;
  end;
  if mSettings.Increment then
  begin
    RaiseBuild(AProject);
  end;
  if not FValues(AProject, mValues) then
  begin
    Exit;
  end;
  WriteFile(AProject, mSettings, mValues);
  SetKey(AProject, mSettings, mValues);
end;

procedure TAtlasSourceInfoParticipant.ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean;
  ADurationMs: Int64);
var
  mOld: string;
begin
  if FSavedKeys.TryGetValue(AProject.FileName, mOld) then
  begin
    FSavedKeys.Remove(AProject.FileName);
    FIo.WriteOption(AProject.FileName, TAtlasSourceInfo.cKeysOption, mOld);
  end;
end;

end.
