/// <summary>Bau-Zwilling: Ziele, Kommandozeile und Ergebnis eines Baus im Hintergrund.</summary>
/// <remarks>
/// Bau-Zwilling (#2303), Rechnung ohne VCL, Open Tools API und Prozesse: Atlas lässt die Projektgruppe vom Server bauen
/// (AtlasServer --build: MSBuild oder eine zweite IDE über Tools/Build-Ide.ps1) und zeigt das Ergebnis in der eigenen
/// IDE.
/// - ParseTargets liest build.twin.targets („Win64/Debug, Win32/Debug“; Plattform und Konfiguration, die Konfiguration
///   darf fehlen).
/// - Arguments setzt die Kommandozeile des Servers zusammen (ein Aufruf je Ziel).
/// - ParseResult wertet das JSON des Servers aus ({"ok", "summary", "steps": [{project, ok, seconds, messages[],
///   output, reason, skipped}]}) und macht daraus die Zeilen der Mehrfach-Builds
///   (Atlas.Plugin.Build.Contract.Matrix): je Projekt und Plattform eine Zeile mit Ergebnis, Dauer, Zahlen und
///   Meldungen; „skipped“ nennt das Projekt, ohne das dieses nicht gebaut werden kann.
/// </remarks>
unit Atlas.Plugin.Build.Twin;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract.Matrix,
  Atlas.Plugin.Build.Contract.Twin;

type
  TAtlasTwinTarget = record
    Platform: string;
    /// <summary>'' = im Projekt eingestellte Konfiguration.</summary>
    Config: string;
  end;

  TAtlasBuildTwin = class
  public
    /// <summary>Ziele aus dem Text (Trenner Komma, Semikolon oder Zeilenumbruch; „Plattform/Konfiguration“);
    /// leere und doppelte Einträge fallen weg.</summary>
    class function ParseTargets(const AText: string): TArray<TAtlasTwinTarget>; static;
    /// <summary>Was der Zwilling baut: die offene Gruppe AGroup, wenn sie als Datei gespeichert ist (die Vorgabegruppe
    /// der IDE hat nur einen Namen), sonst das aktive Projekt AActive.</summary>
    class function ProjectToBuild(const AGroup, AActive: string): string; static;
    /// <summary>Name des Projekts AProjectFile ohne Pfad und Endung.</summary>
    class function ProjectTitle(const AProjectFile: string): string; static;
    /// <summary>Ziel ATarget als Text „Plattform/Konfiguration“.</summary>
    class function TargetName(const ATarget: TAtlasTwinTarget): string; static;
    /// <summary>Argumente für AtlasServer: AProject für ATarget bauen, nur Geändertes. AWay: Einstellung
    /// build.twin.way; AScript: Tools\Build-Ide.ps1 für die zweite IDE, '' = nicht gefunden.</summary>
    class function Arguments(const AProject: string; const ATarget: TAtlasTwinTarget; const AWay, AScript: string):
      string; static;
    /// <summary>Zeilen aus dem JSON des Servers für das Ziel ATarget. False mit Grund in AError, wenn es kein JSON mit
    /// „steps“ ist; bricht der Bau ab, ist die Antwort leer.</summary>
    class function ParseResult(const AJson: string; const ATarget: TAtlasTwinTarget;
      out ARows: TArray<TAtlasMatrixRow>; out AError: string): Boolean; static;
    /// <summary>Fortschritt des Ziels ATarget aus dem Text AText, den der Server während des Laufs auf stderr
    /// schreibt.</summary>
    class function ParseProgress(const AText: string; const ATarget: TAtlasTwinTarget): TAtlasTwinProgress; static;
  end;

implementation

uses
  System.JSON,
  Atlas.Text.CommandLine,
  Atlas.Text.Json,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.Matrix;

const
  cSeparator = '/';
  /// <summary>Anfang der Argumente, danach das Projekt.</summary>
  cArgBuild = '--build ';
  /// <summary>Antwort als JSON; übersetzt wird nur Geändertes.</summary>
  cArgFixed = ' --format json --build-mode make';
  /// <summary>Weg.</summary>
  cArgWay = ' --build-way ';
  /// <summary>Skript der zweiten IDE.</summary>
  cArgScript = ' --build-script ';
  /// <summary>Plattform.</summary>
  cArgPlatform = ' --platform ';
  /// <summary>Konfiguration.</summary>
  cArgConfig = ' --config ';
  /// <summary>Werte von "way" im Fortschritt.</summary>
  cWayNames: array[TAtlasTwinWay] of string = ('', 'compiler', 'ide');
  cMsPerSecond = 1000;

function SeverityOf(const AText: string): TAtlasCompilerSeverity;
begin
  Result := TAtlasCompilerSeverity.Info;
  if AText.StartsWith('fatal', True) then
  begin
    Result := TAtlasCompilerSeverity.Fatal;
  end
  else if AText.StartsWith('error', True) then
  begin
    Result := TAtlasCompilerSeverity.Error;
  end
  else if AText.StartsWith('warn', True) then
  begin
    Result := TAtlasCompilerSeverity.Warning;
  end
  else if AText.StartsWith('hint', True) then
  begin
    Result := TAtlasCompilerSeverity.Hint;
  end;
end;

function MessageOf(AItem: TJSONObject): TAtlasCompilerMessage;
begin
  Result := Default(TAtlasCompilerMessage);
  Result.FileName := TJsonRead.Text(AItem, 'file');
  Result.Line := TJsonRead.Int(AItem, 'line');
  Result.Column := TJsonRead.Int(AItem, 'column');
  Result.Severity := SeverityOf(TJsonRead.Text(AItem, 'severity'));
  Result.Code := TJsonRead.Text(AItem, 'code');
  Result.Text := TJsonRead.Text(AItem, 'text');
end;

function RowOf(AStep: TJSONObject; const ATarget: TAtlasTwinTarget): TAtlasMatrixRow;
var
  mMessages: TArray<TAtlasCompilerMessage>;
  mItem: TJSONObject;
  mReason, mSkipped: string;
  mCombo: TAtlasMatrixCombo;
begin
  mMessages := nil;
  for mItem in TJsonRead.Objects(AStep, 'messages') do
  begin
    mMessages := mMessages + [MessageOf(mItem)];
  end;
  mReason := TJsonRead.Text(AStep, 'reason');
  mSkipped := TJsonRead.Text(AStep, 'skipped');
  mCombo.Project := TJsonRead.Text(AStep, 'project');
  mCombo.Config := ATarget.Config;
  mCombo.Platform := ATarget.Platform;
  Result := TAtlasBuildMatrix.Built(mCombo, TJsonRead.Flag(AStep, 'ok'),
    Int64(TJsonRead.Int(AStep, 'seconds')) * cMsPerSecond, mMessages);
  Result.Output := TJsonRead.Text(AStep, 'output');
  if mSkipped <> '' then
  begin
    Result.State := TAtlasMatrixState.Skipped;
    Result.Reason := TAtlasBuildTwin.ProjectTitle(mSkipped);
  end
  else if (mReason <> '') and (Result.State = TAtlasMatrixState.Failed) and (Length(mMessages) = 0) then
  begin
    Result.State := TAtlasMatrixState.NotBuilt;
    Result.Reason := mReason;
  end;
end;

/// <summary>Setzt die Zeile ARow anstelle der Zeile desselben Projekts in ARows; ein unbekanntes Projekt kommt dazu.
/// </summary>
procedure PutRow(var ARows: TArray<TAtlasMatrixRow>; const ARow: TAtlasMatrixRow);
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(ARows) do
  begin
    if TPathKeys.Same(ARows[mIndex].Combo.Project, ARow.Combo.Project) then
    begin
      ARows[mIndex] := ARow;
      Exit;
    end;
  end;
  ARows := ARows + [ARow];
end;

/// <summary>Zeile des Projekts AProject im Zustand AState, ohne Ergebnis.</summary>
function OpenRow(const AProject: string; const ATarget: TAtlasTwinTarget; AState: TAtlasMatrixState):
  TAtlasMatrixRow;
begin
  Result := Default(TAtlasMatrixRow);
  Result.Combo.Project := AProject;
  Result.Combo.Config := ATarget.Config;
  Result.Combo.Platform := ATarget.Platform;
  Result.State := AState;
end;

/// <summary>Weg mit dem Namen AName; ADefault, wenn es ihn nicht gibt.</summary>
function WayOf(const AName: string; ADefault: TAtlasTwinWay): TAtlasTwinWay;
var
  mWay: TAtlasTwinWay;
begin
  Result := ADefault;
  for mWay := Succ(Low(TAtlasTwinWay)) to High(TAtlasTwinWay) do
  begin
    if SameText(AName, cWayNames[mWay]) then
    begin
      Result := mWay;
    end;
  end;
end;

/// <summary>Name und Wert eines Arguments; '' ohne Wert.</summary>
function Argument(const AName, AValue: string): string;
begin
  Result := '';
  if AValue <> '' then
  begin
    Result := AName + TTextCommandLine.Quote(AValue);
  end;
end;

/// <summary>Trägt eine Zeile ALine des Fortschritts in AProgress ein; anderer Text ist nur gemerkt, eine erst halb
/// geschriebene Zeile ändert nichts.</summary>
procedure TakeProgress(const ALine: string; const ATarget: TAtlasTwinTarget; var AProgress: TAtlasTwinProgress);
var
  mLine, mStep: TJSONObject;
  mProject: string;
begin
  mLine := TJsonRead.ParseObjectOrEmpty(ALine.Trim);
  try
    AProgress.Way := WayOf(TJsonRead.Text(mLine, 'way'), AProgress.Way);
    for mProject in TJsonRead.Strings(mLine, 'projects') do
    begin
      PutRow(AProgress.Rows, OpenRow(mProject, ATarget, TAtlasMatrixState.Pending));
    end;
    mProject := TJsonRead.Text(mLine, 'building');
    if mProject <> '' then
    begin
      PutRow(AProgress.Rows, OpenRow(mProject, ATarget, TAtlasMatrixState.Building));
    end;
    mStep := TJsonRead.Obj(mLine, 'step');
    if mStep <> nil then
    begin
      PutRow(AProgress.Rows, RowOf(mStep, ATarget));
    end;
    if TJsonRead.Text(mLine, 'error') <> '' then
    begin
      AProgress.Error := TJsonRead.Text(mLine, 'error');
    end;
    if (ALine.Trim <> '') and not ALine.Trim.StartsWith('{') then
    begin
      AProgress.Text := ALine.Trim;
    end;
  finally
    mLine.Free;
  end;
end;

{ TAtlasBuildTwin }

class function TAtlasBuildTwin.ParseTargets(const AText: string): TArray<TAtlasTwinTarget>;
var
  mPart: string;
  mTarget, mKnown: TAtlasTwinTarget;
  mAt: Integer;
  mDuplicate: Boolean;
begin
  Result := nil;
  for mPart in AText.Replace(#13#10, ',').Replace(#10, ',').Replace(';', ',').Split([',']) do
  begin
    mAt := mPart.IndexOf(cSeparator);
    mTarget := Default(TAtlasTwinTarget);
    if mAt < 0 then
    begin
      mTarget.Platform := mPart.Trim;
    end
    else
    begin
      mTarget.Platform := mPart.Substring(0, mAt).Trim;
      mTarget.Config := mPart.Substring(mAt + 1).Trim;
    end;
    mDuplicate := mTarget.Platform = '';
    for mKnown in Result do
    begin
      mDuplicate := mDuplicate or (SameText(mKnown.Platform, mTarget.Platform) and
        SameText(mKnown.Config, mTarget.Config));
    end;
    if not mDuplicate then
    begin
      Result := Result + [mTarget];
    end;
  end;
end;

class function TAtlasBuildTwin.ProjectToBuild(const AGroup, AActive: string): string;
begin
  Result := AActive;
  if SameText(ExtractFileExt(AGroup), '.groupproj') and FileExists(AGroup) then
  begin
    Result := AGroup;
  end;
end;

class function TAtlasBuildTwin.ProjectTitle(const AProjectFile: string): string;
begin
  Result := ChangeFileExt(ExtractFileName(AProjectFile), '');
end;

class function TAtlasBuildTwin.TargetName(const ATarget: TAtlasTwinTarget): string;
begin
  Result := ATarget.Platform;
  if ATarget.Config <> '' then
  begin
    Result := Result + cSeparator + ATarget.Config;
  end;
end;

class function TAtlasBuildTwin.Arguments(const AProject: string; const ATarget: TAtlasTwinTarget; const AWay,
  AScript: string): string;
begin
  Result := Argument(cArgBuild, AProject) + cArgFixed + Argument(cArgWay, AWay) + Argument(cArgScript, AScript) +
    Argument(cArgPlatform, ATarget.Platform) + Argument(cArgConfig, ATarget.Config);
end;

class function TAtlasBuildTwin.ParseResult(const AJson: string; const ATarget: TAtlasTwinTarget;
  out ARows: TArray<TAtlasMatrixRow>; out AError: string): Boolean;
var
  mRoot: TJSONObject;
  mStep: TJSONObject;
begin
  ARows := nil;
  AError := '';
  mRoot := TJsonRead.ParseObjectOrEmpty(AJson.Trim);
  try
    Result := TJsonRead.Items(mRoot, 'steps') <> nil;
    if not Result then
    begin
      AError := AJson.Trim;
      Exit;
    end;
    for mStep in TJsonRead.Objects(mRoot, 'steps') do
    begin
      ARows := ARows + [RowOf(mStep, ATarget)];
    end;
  finally
    mRoot.Free;
  end;
end;

class function TAtlasBuildTwin.ParseProgress(const AText: string; const ATarget: TAtlasTwinTarget):
  TAtlasTwinProgress;
var
  mLine: string;
begin
  Result := Default(TAtlasTwinProgress);
  for mLine in AText.Split([#10]) do
  begin
    TakeProgress(mLine, ATarget, Result);
  end;
end;

end.
