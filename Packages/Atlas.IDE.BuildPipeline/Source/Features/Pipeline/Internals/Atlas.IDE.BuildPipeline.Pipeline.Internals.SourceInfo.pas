/// <summary>Angaben zum Quelltextstand als Include-Datei (Commit, Branch, Datum, Konfiguration …), ohne VCL und Open
/// Tools API.</summary>
/// <remarks>
/// Angaben zum Quelltextstand als Include-Datei (#2628, #532), ohne VCL und Open Tools API: Vor dem Bauen schreibt die
/// Build-Pipeline eine Datei mit Konstanten (Commit, Branch, geänderte Dateien, Datum, Konfiguration, Plattform), die
/// das Programm mit {$I Projekt.BuildInfo.inc} einbindet, etwa für „Über“-Dialog und Absturzbericht. Hier liegen
/// Text und Entscheidung; den Ablauf (schreiben, Schlüssel setzen und zurücksetzen, Build-Nummer) hat der Teilnehmer
/// Atlas.IDE.BuildPipeline.Pipeline.Adapters.SourceInfo, die Platte Atlas.IDE.BuildPipeline.Pipeline.Providers.
/// SourceInfoDisk.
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
unit Atlas.IDE.BuildPipeline.Pipeline.Internals.SourceInfo;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Events,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.SourceInfo;

type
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

end.
