/// <summary>Skript-Engine „atlas“ für die Code-Vorlagen der IDE: reicht den Skripttext an die Anbieter der
/// Vorlagenskripte (#2656).</summary>
/// <remarks>Eine Vorlage mit
///   &lt;script language="atlas" onenter="true"&gt;issue := atlas.issue; issueTitle := atlas.issueTitle&lt;/script&gt;
/// lässt die IDE beim Einsetzen hier ausführen: Die Engine reicht den Text des Skripts an den Anbieter von
/// IAtlasCodeTemplateScripts (Modul Editor) und setzt die Werte in die gleichnamigen Platzhalter der Vorlage.
/// - Angemeldet wird einmal je Sitzung der IDE und nur mit editor.templateScripts. Die IDE kennt kein Abmelden: Beim
///   Abbau vergisst die Engine ihren Anbieter und tut danach nichts mehr, die Vorlage läuft als Text weiter. Weil die
///   IDE die Engine auch nach dem Entladen von Atlas noch fragt und freigibt, bleibt das Package ab dem Anmelden im
///   Speicher (#4695).
/// - Ohne Anbieter, mit editor.templateScripts aus oder bei einem Fehler setzt sie nichts und bricht die Vorlage nicht
///   ab (Cancel bleibt False). Fehler landen im Protokoll, nie als Meldung.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Base.CodeTemplates.Hosting.Engine;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.IDE.Base.Foundation.CodeTemplates;

type
  /// <summary>Liefert den laufenden Anbieter; nil ohne.</summary>
  TAtlasCodeTemplateScriptsFunc = reference to function: IAtlasCodeTemplateScripts;

  /// <summary>Anmeldung der Skript-Engine bei der IDE. Weil die IDE kein Abmelden kennt, hält der Besitzer das
  /// Objekt über Stop hinaus bis zum Ende der Sitzung und startet dasselbe erneut.</summary>
  TAtlasIdeCodeTemplateEngine = class
  public const
    /// <summary>Sprache im Attribut language des Skripts.</summary>
    cLanguage = 'atlas';
  private
    FScripts: TAtlasCodeTemplateScriptsFunc;
    FRegistered: Boolean;
    FStarted: Boolean;
    /// <summary>Marke für die bei der IDE angemeldete Engine; gilt bis zur Freigabe.</summary>
    FAlive: IAtlasRequestAlive;
  protected
    /// <summary>Gibt der IDE eine Engine; False, wenn sie keine annimmt (ohne Code-Vorlagen).</summary>
    function RegisterAtIde: Boolean; virtual;
  public
    /// <summary>Noch nicht gestartete Anmeldung.</summary>
    constructor Create;
    /// <summary>Die angemeldete Engine tut danach nichts mehr.</summary>
    destructor Destroy; override;
    /// <summary>Engine bei der IDE anmelden (einmal je Sitzung, nur mit editor.templateScripts) und AScripts als
    /// Quelle des Anbieters merken.</summary>
    procedure Start(const AScripts: TAtlasCodeTemplateScriptsFunc);
    /// <summary>Anbieter vergessen; die angemeldete Engine tut danach nichts mehr.</summary>
    procedure Stop;
    /// <summary>True, solange die Engine bei der IDE angemeldet ist.</summary>
    function Started: Boolean;
    /// <summary>Ist die Engine in dieser Sitzung bei der IDE angemeldet?</summary>
    function Registered: Boolean;
    /// <summary>Werte des Anbieters für AScript (ACurrent: Platzhalter der Vorlage); nil ohne Anbieter oder mit
    /// editor.templateScripts aus.</summary>
    function PointsFor(const AScript: string;
      const ACurrent: TArray<TAtlasCodeTemplatePoint>): TArray<TAtlasCodeTemplatePoint>;
  end;

implementation

uses
  ToolsAPI,
  CodeTemplateAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.UnloadSafety,
  Atlas.Plugin.Settings.Access;

const
  /// <summary>Grund für TAtlasUnloadSafety (Protokoll, nie übersetzt).</summary>
  cKeptReason = 'script engine of the code templates';

type
  /// <summary>Was die IDE aufruft; fragt bei jedem Aufruf die Anmeldung, solange sie lebt.</summary>
  TScriptEngine = class(TInterfacedObject, IOTACodeTemplateScriptEngine)
  private
    FOwner: TAtlasIdeCodeTemplateEngine;
    /// <summary>Marke der Anmeldung; vor jedem Zugriff auf FOwner geprüft.</summary>
    FAlive: IAtlasRequestAlive;
  public
    /// <summary>Engine der Anmeldung AOwner mit ihrer Marke AAlive.</summary>
    constructor Create(AOwner: TAtlasIdeCodeTemplateEngine; const AAlive: IAtlasRequestAlive);
    function GetIDString: WideString;
    function GetLanguage: WideString;
    procedure Execute(const ATemplate: IOTACodeTemplate; const APoint: IOTACodeTemplatePoint;
      const ASyncPoints: IOTASyncEditPoints; const AScript: IOTACodeTemplateScript; var Cancel: Boolean);
  end;

/// <summary>Platzhalter der Vorlage mit ihren Werten.</summary>
function CurrentPoints(const ATemplate: IOTACodeTemplate): TArray<TAtlasCodeTemplatePoint>;
var
  mIndex: Integer;
  mPoint: IOTACodeTemplatePoint;
begin
  Result := nil;
  SetLength(Result, ATemplate.PointsCount);
  for mIndex := 0 to ATemplate.PointsCount - 1 do
  begin
    mPoint := ATemplate.Points[mIndex];
    Result[mIndex].Name := '';
    Result[mIndex].Value := '';
    if mPoint <> nil then
    begin
      Result[mIndex].Name := mPoint.ID;
      Result[mIndex].Value := mPoint.Value;
    end;
  end;
end;

{ TScriptEngine }

constructor TScriptEngine.Create(AOwner: TAtlasIdeCodeTemplateEngine; const AAlive: IAtlasRequestAlive);
begin
  inherited Create;
  FOwner := AOwner;
  FAlive := AAlive;
end;

function TScriptEngine.GetIDString: WideString;
begin
  Result := 'Atlas.CodeTemplates.ScriptEngine';
end;

function TScriptEngine.GetLanguage: WideString;
begin
  Result := TAtlasIdeCodeTemplateEngine.cLanguage;
end;

procedure TScriptEngine.Execute(const ATemplate: IOTACodeTemplate; const APoint: IOTACodeTemplatePoint;
  const ASyncPoints: IOTASyncEditPoints; const AScript: IOTACodeTemplateScript; var Cancel: Boolean);
var
  mPoint: TAtlasCodeTemplatePoint;
  mTarget: IOTACodeTemplatePoint;
begin
  Cancel := False;
  if not FAlive.Alive or (ATemplate = nil) or (AScript = nil) then
  begin
    Exit;
  end;
  try
    for mPoint in FOwner.PointsFor(AScript.Script, CurrentPoints(ATemplate)) do
    begin
      mTarget := ATemplate.FindPoint(mPoint.Name);
      if mTarget <> nil then
      begin
        mTarget.Value := mPoint.Value;
      end;
    end;
  except
    on E: Exception do
    begin
      // Die Vorlage läuft weiter; nur ins Protokoll, nie als Meldung.
      TAtlasGuard.Log('Code-Vorlagen: Skript „atlas“ fehlgeschlagen: ' + TAtlasGuard.ErrorText(E));
      TAtlasGuard.Report(TAtlasFeature.CodeTemplates, E);
    end;
  end;
end;

{ TAtlasIdeCodeTemplateEngine }

constructor TAtlasIdeCodeTemplateEngine.Create;
begin
  inherited Create;
  FAlive := TAtlasRequestAlive.Create;
end;

destructor TAtlasIdeCodeTemplateEngine.Destroy;
begin
  FAlive.Kill;
  inherited Destroy;
end;

function TAtlasIdeCodeTemplateEngine.RegisterAtIde: Boolean;
var
  mServices: IOTACodeTemplateServices;
  mEngine: IOTACodeTemplateScriptEngine;
begin
  Result := Supports(BorlandIDEServices, IOTACodeTemplateServices, mServices);
  if Result then
  begin
    // Erst in eine Variable: Ein Objekt direkt am const-Parameter würde nie freigegeben.
    mEngine := TScriptEngine.Create(Self, FAlive);
    mServices.RegisterScriptEngine(mEngine);
  end;
end;

procedure TAtlasIdeCodeTemplateEngine.Start(const AScripts: TAtlasCodeTemplateScriptsFunc);
begin
  FScripts := AScripts;
  FStarted := True;
  if FRegistered or not TAtlasSettings.Current.TemplateScripts then
  begin
    Exit;
  end;
  FRegistered := RegisterAtIde;
  if FRegistered then
  begin
    TAtlasUnloadSafety.KeepLoaded(HInstance, cKeptReason);
  end;
end;

procedure TAtlasIdeCodeTemplateEngine.Stop;
begin
  FScripts := nil;
  FStarted := False;
end;

function TAtlasIdeCodeTemplateEngine.Started: Boolean;
begin
  Result := FStarted;
end;

function TAtlasIdeCodeTemplateEngine.Registered: Boolean;
begin
  Result := FRegistered;
end;

function TAtlasIdeCodeTemplateEngine.PointsFor(const AScript: string;
  const ACurrent: TArray<TAtlasCodeTemplatePoint>): TArray<TAtlasCodeTemplatePoint>;
var
  mScripts: IAtlasCodeTemplateScripts;
begin
  Result := nil;
  if not Assigned(FScripts) or not TAtlasSettings.Current.TemplateScripts or
    TAtlasGuard.Disabled(TAtlasFeature.CodeTemplates) then
  begin
    Exit;
  end;
  mScripts := FScripts();
  if mScripts <> nil then
  begin
    Result := mScripts.Run(AScript, ACurrent);
  end;
end;

end.
