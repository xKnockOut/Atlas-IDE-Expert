/// <summary>Skript-Engine „atlas“ für die Code-Vorlagen der IDE: reicht den Skripttext an die Anbieter der
/// Vorlagenskripte.</summary>
/// <remarks>
/// Skript-Engine „atlas“ für die Code-Vorlagen der IDE (#2656). Eine Vorlage mit
///   &lt;script language="atlas" onenter="true"&gt;issue := atlas.issue; issueTitle := atlas.issueTitle&lt;/script&gt;
/// lässt die IDE beim Einsetzen hier ausführen: Die Engine reicht den Text des Skripts an den Anbieter von
/// IAtlasCodeTemplateScripts (Modul Editor) und setzt die Werte in die gleichnamigen Platzhalter der Vorlage.
/// - Angemeldet wird einmal je Sitzung der IDE und nur mit editor.templateScripts. Die IDE kennt kein Abmelden: Beim
///   Abbau vergisst die Engine ihren Anbieter und tut danach nichts mehr, die Vorlage läuft als Text weiter.
/// - Ohne Anbieter, mit editor.templateScripts aus oder bei einem Fehler setzt sie nichts und bricht die Vorlage nicht
///   ab (Cancel bleibt False). Fehler landen im Protokoll, nie als Meldung.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Base.CodeTemplates.Hosting.Engine;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.CodeTemplates;

type
  /// <summary>Liefert den laufenden Anbieter; nil ohne.</summary>
  TAtlasCodeTemplateScriptsFunc = reference to function: IAtlasCodeTemplateScripts;

  TAtlasIdeCodeTemplateEngine = class
  public const
    /// <summary>Sprache im Attribut language des Skripts.</summary>
    cLanguage = 'atlas';
  private class var
    FScripts: TAtlasCodeTemplateScriptsFunc;
    FRegistered: Boolean;
    FStarted: Boolean;
  public
    /// <summary>Engine bei der IDE anmelden (einmal je Sitzung, nur mit editor.templateScripts) und AScripts als
    /// Quelle des Anbieters merken.</summary>
    class procedure Start(const AScripts: TAtlasCodeTemplateScriptsFunc); static;
    /// <summary>Anbieter vergessen; die angemeldete Engine tut danach nichts mehr.</summary>
    class procedure Stop; static;
    /// <summary>True, solange die Engine bei der IDE angemeldet ist.</summary>
    class function Started: Boolean; static;
    /// <summary>Ist die Engine in dieser Sitzung bei der IDE angemeldet?</summary>
    class function Registered: Boolean; static;
    /// <summary>Werte des Anbieters für AScript (ACurrent: Platzhalter der Vorlage); nil ohne Anbieter oder mit
    /// editor.templateScripts aus.</summary>
    class function PointsFor(const AScript: string;
      const ACurrent: TArray<TAtlasCodeTemplatePoint>): TArray<TAtlasCodeTemplatePoint>; static;
  end;

implementation

uses
  ToolsAPI,
  CodeTemplateAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Access;

type
  /// <summary>Was die IDE aufruft; hält keinen Zustand, fragt bei jedem Aufruf TAtlasIdeCodeTemplateEngine.</summary>
  TScriptEngine = class(TInterfacedObject, IOTACodeTemplateScriptEngine)
  public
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
  if (ATemplate = nil) or (AScript = nil) then
  begin
    Exit;
  end;
  try
    for mPoint in TAtlasIdeCodeTemplateEngine.PointsFor(AScript.Script, CurrentPoints(ATemplate)) do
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

class procedure TAtlasIdeCodeTemplateEngine.Start(const AScripts: TAtlasCodeTemplateScriptsFunc);
var
  mServices: IOTACodeTemplateServices;
  mEngine: IOTACodeTemplateScriptEngine;
begin
  FScripts := AScripts;
  FStarted := True;
  if FRegistered or not TAtlasSettings.Current.TemplateScripts then
  begin
    Exit;
  end;
  if Supports(BorlandIDEServices, IOTACodeTemplateServices, mServices) then
  begin
    // Erst in eine Variable: Ein Objekt direkt am const-Parameter würde nie freigegeben.
    mEngine := TScriptEngine.Create;
    mServices.RegisterScriptEngine(mEngine);
    FRegistered := True;
  end;
end;

class procedure TAtlasIdeCodeTemplateEngine.Stop;
begin
  FScripts := nil;
  FStarted := False;
end;

class function TAtlasIdeCodeTemplateEngine.Started: Boolean;
begin
  Result := FStarted;
end;

class function TAtlasIdeCodeTemplateEngine.Registered: Boolean;
begin
  Result := FRegistered;
end;

class function TAtlasIdeCodeTemplateEngine.PointsFor(const AScript: string;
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
