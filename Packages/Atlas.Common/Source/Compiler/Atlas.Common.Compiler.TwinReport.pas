/// <summary>Bericht über einen Bau im Hintergrund (#2303): Fortschritt je Zeile und Ergebnis, gleich für MSBuild und
/// die zweite IDE.</summary>
/// <remarks>
/// - Fortschritt (Format Json): je Zeile ein JSON-Objekt, wie Tools/Build-Ide.ps1 es auf stderr schreibt:
///   {"projects":[…]}, {"building":"…"}, {"step":{…}} und {"error":"…"}; dazu {"way":"compiler"|"ide"}.
/// - Schritt: project, ok, seconds, output, summary {fatals, errors, warnings, hints} und messages [{severity, file,
///   line, column, code, text}] mit Zeilen ab 1; ohne Bau stattdessen reason (Grund) oder skipped (das Projekt, das
///   fehlt).
/// - Ergebnis: {"ok", "way", "summary", "steps"}.
/// - Take übernimmt die Zeilen des Skripts unverändert und merkt sich seine Schritte: Das Ergebnis bildet immer der
///   Bericht, auch wenn das Skript mittendrin endet.
/// - JSON enthält nur ASCII-Zeichen: Wer die Ausgabe umleitet, braucht ihre Kodierung nicht zu kennen.
/// </remarks>
unit Atlas.Common.Compiler.TwinReport;

interface

uses
  System.JSON,
  Atlas.Common.Compiler.Contract,
  Atlas.Common.Process.Contract,
  Atlas.Common.Compiler.TwinPlan;

{$SCOPEDENUMS ON}

type
  /// <summary>Form von Fortschritt und Ergebnis: lesbarer Text oder JSON.</summary>
  TTwinReportFormat = (Text, Json);

  /// <summary>Zahl der Meldungen je Schweregrad.</summary>
  TTwinCounts = array[TCompilerSeverity] of Integer;

  /// <summary>Ergebnis eines Projekts.</summary>
  TTwinStepResult = record
    /// <summary>Projektdatei.</summary>
    Project: string;
    /// <summary>Gebaut, ohne Fehler.</summary>
    Ok: Boolean;
    /// <summary>Dauer in Sekunden.</summary>
    Seconds: Integer;
    /// <summary>Gebaute Datei; leer, wenn unbekannt.</summary>
    Output: string;
    /// <summary>Meldungen des Compilers.</summary>
    Messages: TArray<TCompilerMessage>;
    /// <summary>Warum das Projekt nicht gebaut wurde; leer sonst.</summary>
    Reason: string;
    /// <summary>Projekt, ohne das dieses nicht gebaut werden kann; leer sonst.</summary>
    Skipped: string;
  end;

  /// <summary>Sammelt die Schritte eines Baus, meldet jeden sofort und bildet am Ende das Ergebnis.</summary>
  TTwinReport = class
  private
    /// <summary>Form von Fortschritt und Ergebnis.</summary>
    FFormat: TTwinReportFormat;
    /// <summary>Empfänger des Fortschritts, je Aufruf eine Zeile.</summary>
    FEmit: TProcessLineEvent;
    /// <summary>Fertige Schritte als JSON.</summary>
    FSteps: TJSONArray;
    /// <summary>Summe der Meldungen aller Schritte.</summary>
    FCounts: TTwinCounts;
    /// <summary>Weg des Baus.</summary>
    FWay: TTwinWay;
    /// <summary>Grund, aus dem der Bau abbrach; leer sonst.</summary>
    FError: string;
    /// <summary>Mindestens ein Projekt ist nicht gebaut.</summary>
    FFailed: Boolean;
    /// <summary>Zahl der angekündigten Projekte; 0, solange keine Liste kam.</summary>
    FExpected: Integer;
    /// <summary>Gibt AObject als Fortschritt weiter und danach frei; nur im Format Json.</summary>
    procedure EmitJson(AObject: TJSONObject);
    /// <summary>Gibt AText als Fortschritt weiter; nur im Format Text.</summary>
    procedure EmitText(const AText: string);
    /// <summary>Nimmt den Schritt AStep auf und zählt ihn mit; AStep gehört danach dem Bericht.</summary>
    procedure Add(AStep: TJSONObject);
  public
    /// <summary>Leerer Bericht; AEmit bekommt jede Zeile des Fortschritts.</summary>
    constructor Create(AFormat: TTwinReportFormat; const AEmit: TProcessLineEvent);
    destructor Destroy; override;
    /// <summary>Der Bau nimmt den Weg AWay und beginnt damit von vorn.</summary>
    procedure Way(AWay: TTwinWay);
    /// <summary>Projekte des Laufs in der Reihenfolge, in der sie gebaut werden.</summary>
    procedure Projects(const AFiles: TArray<string>);
    /// <summary>AProject wird jetzt gebaut.</summary>
    procedure Building(const AProject: string);
    /// <summary>AResult ist fertig.</summary>
    procedure Done(const AResult: TTwinStepResult);
    /// <summary>Der Bau bricht mit dem Grund AReason ab.</summary>
    procedure Fail(const AReason: string);
    /// <summary>Übernimmt die Zeile ALine von Tools/Build-Ide.ps1; False, wenn sie kein Fortschritt ist.</summary>
    function Take(const ALine: string): Boolean;
    /// <summary>Übernimmt die Schritte aus dem Ergebnis AText von Tools/Build-Ide.ps1, das ältere Fassungen erst am
    /// Ende melden; False, wenn keines darin steht.</summary>
    function TakeResult(const AText: string): Boolean;
    /// <summary>True, wenn jedes angekündigte Projekt fertig ist.</summary>
    function Complete: Boolean;
    /// <summary>True, wenn mindestens ein Projekt gebaut wurde, keines scheiterte und der Bau nicht abbrach.</summary>
    function Ok: Boolean;
    /// <summary>Zahl der fertigen Schritte.</summary>
    function Count: Integer;
    /// <summary>Ergebnis als JSON.</summary>
    function Json: string;
    /// <summary>Ergebnis als Text: Weg, je Projekt eine Zeile mit seinen Meldungen, Summe.</summary>
    function Text: string;
    /// <summary>Grund, aus dem der Bau abbrach; leer sonst.</summary>
    property Error: string read FError;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Text.Json,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Projects.Paths;

type
  /// <summary>Texte der Unit in beiden Sprachen.</summary>
  TTwinReportText = (WayCompiler, WayIde, Building, Built, Failed, Skipped, Total);

const
  /// <summary>Texte des Formats Text.</summary>
  cTexts: array[TTwinReportText] of TAtlasText = (
    (De: 'Gebaut mit MSBuild und dem Kommandozeilen-Compiler';
    En: 'Built with MSBuild and the command line compiler'),
    (De: 'Gebaut in einer zweiten IDE'; En: 'Built in a second IDE'),
    (De: 'Baut %s …'; En: 'Building %s …'),
    (De: 'OK    %s (%d s)'; En: 'OK    %s (%d s)'),
    (De: 'FEHL  %s (%d s)'; En: 'FAIL  %s (%d s)'),
    (De: 'AUSG  %s (ohne %s)'; En: 'SKIP  %s (without %s)'),
    (De: 'Gesamt: %d Fehler, %d Warnungen, %d Hinweise'; En: 'Total: %d errors, %d warnings, %d hints'));

  /// <summary>Werte von "way".</summary>
  cWayNames: array[TTwinWay] of string = ('', 'compiler', 'ide');
  /// <summary>Werte von "severity".</summary>
  cSeverityNames: array[TCompilerSeverity] of string = ('hint', 'warning', 'error', 'fatal');
  /// <summary>Namen in "summary".</summary>
  cCountNames: array[TCompilerSeverity] of string = ('hints', 'warnings', 'errors', 'fatals');

/// <summary>Meldung AItem als JSON, Zeile und Spalte ab 1; was fehlt, bleibt weg.</summary>
function MessageJson(const AItem: TCompilerMessage): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('severity', cSeverityNames[AItem.Severity]);
  TJsonBuild.AddText(Result, 'file', AItem.FileName);
  TJsonBuild.AddNumber(Result, 'line', AItem.Line + 1);
  TJsonBuild.AddNumber(Result, 'column', AItem.Column + 1);
  TJsonBuild.AddText(Result, 'code', AItem.Code);
  Result.AddPair('text', AItem.Text);
end;

/// <summary>ACounts als "summary", der schwerste Grad zuerst.</summary>
function CountsJson(const ACounts: TTwinCounts): TJSONObject;
var
  mSeverity: TCompilerSeverity;
begin
  Result := TJSONObject.Create;
  for mSeverity := High(TCompilerSeverity) downto Low(TCompilerSeverity) do
  begin
    Result.AddPair(cCountNames[mSeverity], TJSONNumber.Create(ACounts[mSeverity]));
  end;
end;

/// <summary>Schritt AResult als JSON.</summary>
function StepJson(const AResult: TTwinStepResult): TJSONObject;
var
  mCounts: TTwinCounts;
  mItem: TCompilerMessage;
  mMessages: TJSONArray;
begin
  Result := TJSONObject.Create;
  Result.AddPair('project', AResult.Project);
  Result.AddPair('ok', TJSONBool.Create(AResult.Ok));
  Result.AddPair('seconds', TJSONNumber.Create(AResult.Seconds));
  TJsonBuild.AddText(Result, 'output', AResult.Output);
  TJsonBuild.AddText(Result, 'reason', AResult.Reason);
  TJsonBuild.AddText(Result, 'skipped', AResult.Skipped);
  if (AResult.Reason = '') and (AResult.Skipped = '') then
  begin
    mCounts := Default(TTwinCounts);
    mMessages := TJSONArray.Create;
    for mItem in AResult.Messages do
    begin
      Inc(mCounts[mItem.Severity]);
      mMessages.AddElement(MessageJson(mItem));
    end;
    Result.AddPair('summary', CountsJson(mCounts));
    Result.AddPair('messages', mMessages);
  end;
end;

/// <summary>Meldung AItem als eingerückte Zeile „Datei(Zeile): Nummer Text“.</summary>
function MessageText(AItem: TJSONObject): string;
begin
  Result := TJsonRead.Text(AItem, 'file');
  if TJsonRead.Int(AItem, 'line') > 0 then
  begin
    Result := Result + '(' + IntToStr(TJsonRead.Int(AItem, 'line')) + ')';
  end;
  Result := '  [' + TJsonRead.Text(AItem, 'severity') + '] ' + Result + ': ' +
    Trim(TJsonRead.Text(AItem, 'code') + ' ' + TJsonRead.Text(AItem, 'text')) + sLineBreak;
end;

/// <summary>Schritt AStep als Zeile, darunter Grund und Meldungen.</summary>
function StepText(AStep: TJSONObject): string;
var
  mName, mSkipped: string;
  mItem: TJSONObject;
begin
  mName := TProjectPaths.BaseName(TJsonRead.Text(AStep, 'project'));
  mSkipped := TJsonRead.Text(AStep, 'skipped');
  if mSkipped <> '' then
  begin
    Result := cTexts[TTwinReportText.Skipped].Fmt([mName, TProjectPaths.BaseName(mSkipped)]);
  end
  else if TJsonRead.Flag(AStep, 'ok') then
  begin
    Result := cTexts[TTwinReportText.Built].Fmt([mName, TJsonRead.Int(AStep, 'seconds')]);
  end
  else
  begin
    Result := cTexts[TTwinReportText.Failed].Fmt([mName, TJsonRead.Int(AStep, 'seconds')]);
  end;
  Result := Result + sLineBreak;
  if TJsonRead.Text(AStep, 'reason') <> '' then
  begin
    Result := Result + '  ' + TJsonRead.Text(AStep, 'reason') + sLineBreak;
  end;
  for mItem in TJsonRead.Objects(AStep, 'messages') do
  begin
    Result := Result + MessageText(mItem);
  end;
end;

{ TTwinReport }

constructor TTwinReport.Create(AFormat: TTwinReportFormat; const AEmit: TProcessLineEvent);
begin
  inherited Create;
  FFormat := AFormat;
  FEmit := AEmit;
  FSteps := TJSONArray.Create;
end;

destructor TTwinReport.Destroy;
begin
  FSteps.Free;
  inherited;
end;

procedure TTwinReport.EmitJson(AObject: TJSONObject);
var
  mLine: string;
begin
  mLine := TJsonBuild.TextAndFree(AObject);
  if FFormat = TTwinReportFormat.Json then
  begin
    FEmit(mLine);
  end;
end;

procedure TTwinReport.EmitText(const AText: string);
begin
  if FFormat = TTwinReportFormat.Text then
  begin
    FEmit(AText);
  end;
end;

procedure TTwinReport.Way(AWay: TTwinWay);
var
  mLine: TJSONObject;
begin
  FWay := AWay;
  FreeAndNil(FSteps);
  FSteps := TJSONArray.Create;
  FCounts := Default(TTwinCounts);
  FFailed := False;
  FExpected := 0;
  FError := '';
  mLine := TJSONObject.Create;
  mLine.AddPair('way', cWayNames[AWay]);
  EmitJson(mLine);
end;

procedure TTwinReport.Projects(const AFiles: TArray<string>);
var
  mLine: TJSONObject;
begin
  FExpected := Length(AFiles);
  mLine := TJSONObject.Create;
  mLine.AddPair('projects', TJsonBuild.Strings(AFiles));
  EmitJson(mLine);
end;

procedure TTwinReport.Building(const AProject: string);
var
  mLine: TJSONObject;
begin
  mLine := TJSONObject.Create;
  mLine.AddPair('building', AProject);
  EmitJson(mLine);
  EmitText(cTexts[TTwinReportText.Building].Fmt([TProjectPaths.BaseName(AProject)]));
end;

procedure TTwinReport.Done(const AResult: TTwinStepResult);
var
  mLine: TJSONObject;
begin
  mLine := TJSONObject.Create;
  mLine.AddPair('step', StepJson(AResult));
  EmitJson(mLine);
  Add(StepJson(AResult));
end;

procedure TTwinReport.Fail(const AReason: string);
var
  mLine: TJSONObject;
begin
  FError := AReason;
  mLine := TJSONObject.Create;
  mLine.AddPair('error', AReason);
  EmitJson(mLine);
end;

procedure TTwinReport.Add(AStep: TJSONObject);
var
  mSeverity: TCompilerSeverity;
begin
  FSteps.AddElement(AStep);
  FFailed := FFailed or not TJsonRead.Flag(AStep, 'ok');
  for mSeverity := Low(TCompilerSeverity) to High(TCompilerSeverity) do
  begin
    Inc(FCounts[mSeverity], TJsonRead.Int(TJsonRead.Obj(AStep, 'summary'), cCountNames[mSeverity]));
  end;
end;

function TTwinReport.Take(const ALine: string): Boolean;
var
  mLine, mStep: TJSONObject;
  mBuilding, mError: string;
begin
  mLine := TJsonRead.ParseObjectOrEmpty(Trim(ALine));
  try
    mStep := TJsonRead.Obj(mLine, 'step');
    mBuilding := TJsonRead.Text(mLine, 'building');
    mError := TJsonRead.Text(mLine, 'error');
    Result := (mStep <> nil) or (mBuilding <> '') or (mError <> '') or (TJsonRead.Items(mLine, 'projects') <> nil);
    if not Result then
    begin
      Exit;
    end;
    if FFormat = TTwinReportFormat.Json then
    begin
      FEmit(Trim(ALine));
    end
    else if mBuilding <> '' then
    begin
      EmitText(cTexts[TTwinReportText.Building].Fmt([TProjectPaths.BaseName(mBuilding)]));
    end;
    if TJsonRead.Items(mLine, 'projects') <> nil then
    begin
      FExpected := TJsonRead.Items(mLine, 'projects').Count;
    end;
    if mStep <> nil then
    begin
      Add(TJSONObject(mStep.Clone));
    end;
    if mError <> '' then
    begin
      FError := mError;
    end;
  finally
    mLine.Free;
  end;
end;

function TTwinReport.TakeResult(const AText: string): Boolean;
var
  mFirst: Integer;
  mRoot, mStep: TJSONObject;
begin
  mFirst := Pos('{', AText);
  mRoot := TJsonRead.ParseObjectOrEmpty(Copy(AText, mFirst, AText.LastIndexOf('}') + 2 - mFirst));
  try
    Result := TJsonRead.Items(mRoot, 'steps') <> nil;
    for mStep in TJsonRead.Objects(mRoot, 'steps') do
    begin
      Add(TJSONObject(mStep.Clone));
    end;
  finally
    mRoot.Free;
  end;
end;

function TTwinReport.Complete: Boolean;
begin
  Result := FSteps.Count >= FExpected;
end;

function TTwinReport.Ok: Boolean;
begin
  Result := (FSteps.Count > 0) and not FFailed and (FError = '');
end;

function TTwinReport.Count: Integer;
begin
  Result := FSteps.Count;
end;

function TTwinReport.Json: string;
var
  mRoot: TJSONObject;
begin
  mRoot := TJSONObject.Create;
  mRoot.AddPair('ok', TJSONBool.Create(Ok));
  TJsonBuild.AddText(mRoot, 'way', cWayNames[FWay]);
  mRoot.AddPair('summary', CountsJson(FCounts));
  mRoot.AddPair('steps', TJSONArray(FSteps.Clone));
  Result := TJsonBuild.TextAndFree(mRoot);
end;

function TTwinReport.Text: string;
var
  mIndex: Integer;
begin
  Result := '';
  if FWay = TTwinWay.Dcc then
  begin
    Result := cTexts[TTwinReportText.WayCompiler].Text + sLineBreak;
  end
  else if FWay = TTwinWay.SecondIde then
  begin
    Result := cTexts[TTwinReportText.WayIde].Text + sLineBreak;
  end;
  for mIndex := 0 to FSteps.Count - 1 do
  begin
    Result := Result + StepText(TJsonRead.AsObject(FSteps.Items[mIndex]));
  end;
  Result := Result + cTexts[TTwinReportText.Total].Fmt([FCounts[TCompilerSeverity.Fatal] +
    FCounts[TCompilerSeverity.Error], FCounts[TCompilerSeverity.Warning], FCounts[TCompilerSeverity.Hint]]);
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Compiler.TwinReport', cTexts);

end.
