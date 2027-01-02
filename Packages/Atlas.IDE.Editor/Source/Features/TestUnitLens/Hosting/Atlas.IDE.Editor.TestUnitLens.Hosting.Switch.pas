/// <summary>Zwischen Unit und Testunit wechseln, eine fehlende Testunit anlegen (#189, #274).</summary>
/// <remarks>
/// atlas.server.testUnit nennt das Gegenstück; fehlt die Testunit, legt das Edit des Servers sie an und trägt sie ins
/// Testprojekt ein, danach wird sie geöffnet. Die Frage läuft im Hintergrund (TAtlasBackgroundRequest): Ein Klick auf
/// die Code Lens hielt die IDE sonst bis zu 9 s an. Meldungen nur als Zeile in der Meldungsansicht, nie als Dialog.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.TestUnitLens.Hosting.Switch;

interface

uses
  Atlas.Plugin.Editor.TestUnit,
  Atlas.Plugin.Lsp.BackgroundRequest,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.ToolsApi.Editor.CommandView,
  Atlas.IDE.Base.Foundation.CodeEdits;

type
  /// <summary>Wechsel zwischen Unit und Testunit.</summary>
  TAtlasIdeTestUnitSwitch = class
  private
    FView: TAtlasEditorCommandView;
    FEdits: IAtlasCodeEdits;
    FRequest: TAtlasBackgroundRequest;
    /// <summary>Antwort des Servers: Gegenstück öffnen bzw. anlegen und öffnen.</summary>
    procedure Answered(const AInfo: TAtlasTestUnitInfo; const AEdit: TLspWorkspaceEdit);
    /// <summary>Den Server für AFileName an der Zeile ALine (0-basiert) im Hintergrund fragen.</summary>
    procedure Ask(const AFileName: string; ALine: Integer);
  public
    /// <summary>AView: Sitzung, Meldungszeile und obere Ansicht; AEdits legt die Testunit an.</summary>
    constructor Create(const AView: TAtlasEditorCommandView; const AEdits: IAtlasCodeEdits);
    /// <summary>Wartet eine laufende Anfrage ab und verwirft ihre Antwort.</summary>
    destructor Destroy; override;
    /// <summary>Zur Testunit bzw. getesteten Unit der oberen Datei; legt eine fehlende Testunit an.</summary>
    procedure Switch;
    /// <summary>Testunit zu AFileName anlegen und ins Testprojekt eintragen bzw. öffnen, wenn es sie schon gibt;
    /// Gerüst zur ersten Klasse der Unit (Assistent der Objektgalerie, #1821).</summary>
    procedure OpenFor(const AFileName: string);
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.SysUtils,
  System.JSON,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Editor.Settings,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Lsp.Session,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Editor.TestUnitLens.Hosting.Texts;

const
  // Der Befehl kann projektweit arbeiten.
  cCommandTimeoutMs = 30000;
  cTestUnitCommand = 'atlas.server.testUnit';

/// <summary>Argumente von atlas.server.testUnit: URI der Datei und Zeile.</summary>
function TestUnitArguments(const AFileName: string; ALine: Integer): string;
var
  mValues: TJSONArray;
begin
  mValues := TJSONArray.Create;
  try
    mValues.Add(TLspSession.PathToUri(AFileName));
    mValues.Add(ALine);
    Result := mValues.ToJSON;
  finally
    mValues.Free;
  end;
end;

/// <summary>Antwort von atlas.server.testUnit gelesen: Gegenstück und gegebenenfalls das Edit zum Anlegen.</summary>
procedure ReadTestUnit(AAnswer: TJSONValue; out AInfo: TAtlasTestUnitInfo; out AEdit: TLspWorkspaceEdit);
begin
  AInfo := TAtlasTestUnitInfo.FromJson(AAnswer,
    function(AUri: string): string
    begin
      Result := TLspSession.UriToPath(AUri);
    end);
  AEdit := Default(TLspWorkspaceEdit);
  if (AAnswer is TJSONObject) and AInfo.CanCreate then
  begin
    AEdit := TLspWorkspaceEditReader.FromJson(TJSONObject(AAnswer).GetValue('edit'));
  end;
end;

{ TAtlasIdeTestUnitSwitch }

constructor TAtlasIdeTestUnitSwitch.Create(const AView: TAtlasEditorCommandView; const AEdits: IAtlasCodeEdits);
begin
  inherited Create;
  FView := AView;
  FEdits := AEdits;
end;

destructor TAtlasIdeTestUnitSwitch.Destroy;
begin
  FreeAndNil(FRequest);
  inherited Destroy;
end;

procedure TAtlasIdeTestUnitSwitch.Answered(const AInfo: TAtlasTestUnitInfo;
  const AEdit: TLspWorkspaceEdit);
var
  mOutcome: TAtlasWorkspaceEditResult;
begin
  if AInfo.CounterpartFile <> '' then
  begin
    TAtlasIdeNavigation.GoToLocation(AInfo.CounterpartFile, 0, 0);
  end
  else if not AInfo.CanCreate or AEdit.IsEmpty then
  begin
    FView.Say(TAtlasTestUnitLensTexts.Fmt(TAtlasTestUnitLensTextId.TestUnitNone, [AInfo.Reason]));
  end
  else
  begin
    // Anlegen und ins Testprojekt eintragen (#274), dann öffnen.
    mOutcome := FEdits.Apply(AEdit,
      TAtlasUnopenedPolicies.FromSetting(TAtlasEditorSettings.Current.OpenForEdits),
      TAtlasStrings.Fmt(TAtlasTextId.TestUnitLensCreate, [AInfo.Counterpart]));
    if mOutcome.Error <> '' then
    begin
      FView.Say(TAtlasStrings.Fmt(TAtlasTextId.EditFailed, [mOutcome.Error]));
    end
    else
    begin
      TAtlasIdeNavigation.GoToLocation(AInfo.NewFile, 0, 0);
    end;
  end;
end;

procedure TAtlasIdeTestUnitSwitch.Ask(const AFileName: string; ALine: Integer);
var
  mArguments: string;
  mRunning: TLspSession;
  mInfo: TAtlasTestUnitInfo;
  mEdit: TLspWorkspaceEdit;
begin
  mRunning := FView.Session;
  if mRunning = nil then
  begin
    FView.Say(TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer));
    Exit;
  end;
  if FRequest = nil then
  begin
    FRequest := TAtlasBackgroundRequest.Create(TAtlasFeature.EditorCommands);
  end;
  // Ein zweiter Klick, solange die erste Antwort aussteht, öffnet nichts doppelt.
  if FRequest.Busy then
  begin
    Exit;
  end;
  mArguments := TestUnitArguments(AFileName, ALine);
  mInfo := Default(TAtlasTestUnitInfo);
  mEdit := Default(TLspWorkspaceEdit);
  FRequest.Start(
    mRunning.Use.Guarded(
      procedure
      var
        mAnswer: TJSONValue;
      begin
        mAnswer := mRunning.RunCommand(cTestUnitCommand, mArguments, cCommandTimeoutMs);
        try
          ReadTestUnit(mAnswer, mInfo, mEdit);
        finally
          mAnswer.Free;
        end;
      end),
    procedure(AOk: Boolean; const AError: string)
    begin
      if not AOk then
      begin
        // Ein stiller Abbruch (Sitzung beendet) ist keine Meldung.
        if not TAtlasBackgroundRequest.Aborted(AError) then
        begin
          FView.Say(TAtlasStrings.Fmt(TAtlasTextId.EditorFailed, [AError]));
        end;
        Exit;
      end;
      TAtlasGuard.Run(TAtlasFeature.EditorCommands,
        procedure
        begin
          Answered(mInfo, mEdit);
        end);
    end);
end;

procedure TAtlasIdeTestUnitSwitch.Switch;
var
  mView: IOTAEditView;
  mFileName: string;
  mLines: TArray<string>;
  mSelection: TLspRange;
begin
  if FView.Current(mView, mFileName, mLines, mSelection) then
  begin
    Ask(mFileName, mSelection.StartPos.Line);
  end;
end;

procedure TAtlasIdeTestUnitSwitch.OpenFor(const AFileName: string);
begin
  // Zeile 0: keine Klasse an der Zeile, der Server nimmt die erste Klasse der Unit.
  Ask(AFileName, 0);
end;

end.
