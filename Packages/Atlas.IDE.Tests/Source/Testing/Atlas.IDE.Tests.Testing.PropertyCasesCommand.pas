/// <summary>Verkleinerten Fall einer Eigenschaftsprüfung als festen Test übernehmen.</summary>
/// <remarks>
/// Verkleinerten Fall einer Eigenschaftsprüfung als festen Test übernehmen (#2629):
/// - Schlägt ein Test mit der Vorlage Atlas.Testing.Properties fehl, endet seine Meldung mit der Zeile
///   „##atlas-property …“ (Atlas.IDE.Tests.Testing.PropertyCases). Wählt der Benutzer im Fenster „Atlas-Tests“ einen
///   solchen Test, bietet das Fenster „Als [TestCase] übernehmen“ an (Offer); ein Fall, den TProperty.Pin schon
///   festhält, ist kein neuer.
/// - Übernehmen (Pin): atlas.server.propertyCase [uri, zeile, typ, fall] legt neben der Testmethode der Eigenschaft
///   die Methode &lt;Name&gt;Pinned an, die den Fall mit TProperty.Pin festhält und die Eigenschaft noch einmal nur mit
///   ihm
///   aufruft; TAtlasTestsHost.ApplyEdit legt das Edit in den Puffer (ein Rückgängig-Schritt).
/// Antworten des Servers erreichen das Objekt nur, solange es lebt und das Modul es hält (Scope von
/// RunServerCommandAsync).</remarks>
unit Atlas.IDE.Tests.Testing.PropertyCasesCommand;

interface

uses
  Atlas.Text.TestResults,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Tests.Testing.Runner,
  Atlas.IDE.Tests.Testing.Explorer,
  Atlas.IDE.Tests.Testing.PropertyCases;

type
  TAtlasIdePropertyCases = class
  private type
    /// <summary>Lebt, solange das Objekt lebt; eine späte Antwort des Servers prüft es.</summary>
    TAlive = class(TInterfacedObject)
    public
      Alive: Boolean;
    end;
  private
    FScope: IAtlasModuleScope;
    FTests: TAtlasIdeTests;
    FAlive: TAlive;
    FAliveRef: IInterface;
    /// <summary>Angebot des gewählten Tests: Datei und Zeile (0-basiert) der Testmethode und der Fall.</summary>
    FFileName: string;
    FLine: Integer;
    FCase: TAtlasPropertyCase;
    /// <summary>Antwort AJson der Übernahme in die Testunit schreiben; ohne Antwort eine Meldung.</summary>
    procedure Applied(const AJson: string);
  public
    /// <summary>AScope und ATests gehören dem Modul und leben länger.</summary>
    constructor Create(const AScope: IAtlasModuleScope; ATests: TAtlasIdeTests);
    destructor Destroy; override;
    /// <summary>Merkt sich den neuen verkleinerten Fall des Tests ANode aus AResults (Fehlschläge mit Marke in der
    /// Meldung); False ohne Fall, ohne Test oder ohne tests.run. Ersetzt das letzte Angebot.</summary>
    function Offer(const ANode: TAtlasTestNode; const AResults: TArray<TTestCaseResult>): Boolean;
    /// <summary>Den gemerkten Fall als Test neben die Eigenschaft schreiben; ohne Angebot nichts.</summary>
    procedure Pin;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.Uris,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Tests.Testing.Host,
  Atlas.IDE.Tests.Testing.Texts;

/// <summary>WorkspaceEdit aus dem JSON der Antwort des Servers.</summary>
function EditOf(const AEditJson: string): TLspWorkspaceEdit;
var
  mValue: TJSONValue;
begin
  mValue := TJSONObject.ParseJSONValue(AEditJson);
  try
    Result := TLspWorkspaceEditReader.FromJson(mValue);
  finally
    mValue.Free;
  end;
end;

{ TAtlasIdePropertyCases }

constructor TAtlasIdePropertyCases.Create(const AScope: IAtlasModuleScope; ATests: TAtlasIdeTests);
begin
  inherited Create;
  FScope := AScope;
  FTests := ATests;
  FLine := -1;
  FAlive := TAlive.Create;
  FAlive.Alive := True;
  FAliveRef := FAlive;
end;

destructor TAtlasIdePropertyCases.Destroy;
begin
  FAlive.Alive := False;
  FAliveRef := nil;
  inherited;
end;

function TAtlasIdePropertyCases.Offer(const ANode: TAtlasTestNode; const AResults: TArray<TTestCaseResult>): Boolean;
begin
  FFileName := '';
  FLine := -1;
  Result := TAtlasSettings.Current.TestRun and (ANode.Kind = TAtlasTestNodeKind.Test) and (ANode.Line >= 0) and
    TAtlasPropertyCases.FindIn(AResults, FCase);
  if Result then
  begin
    FFileName := ANode.FileName;
    FLine := ANode.Line;
  end;
end;

procedure TAtlasIdePropertyCases.Pin;
var
  mSelf: TAtlasIdePropertyCases;
  mAlive: TAlive;
  mAliveRef: IInterface;
  mAsked: Boolean;
begin
  if FFileName = '' then
  begin
    Exit;
  end;
  mSelf := Self;
  mAlive := FAlive;
  mAliveRef := FAliveRef;
  mAsked := (TAtlasTestsHost.ActiveSession <> nil) and TAtlasTestsHost.RunServerCommandAsync(FScope,
    TAtlasFeature.Build, TAtlasPropertyCases.cCommand,
    TAtlasPropertyCases.ApplyJson(TLspUris.FromPath(FFileName), FLine, FCase), TAtlasPropertyCases.cTimeoutMs,
    procedure(AAnswer: string)
    begin
      if (mAliveRef <> nil) and mAlive.Alive then
      begin
        mSelf.Applied(AAnswer);
      end;
    end);
  if not mAsked then
  begin
    FTests.Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.PropertyNoServer));
  end;
end;

procedure TAtlasIdePropertyCases.Applied(const AJson: string);
var
  mApplied: TAtlasPropertyApplied;
  mOutcome: TAtlasWorkspaceEditResult;
begin
  if not TAtlasPropertyCases.ParseApplied(AJson, mApplied) then
  begin
    FTests.Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.PropertyNoServer));
    Exit;
  end;
  if mApplied.EditJson = '' then
  begin
    FTests.Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.PropertyRefused, [mApplied.Reason]));
    Exit;
  end;
  mOutcome := TAtlasTestsHost.ApplyEdit(EditOf(mApplied.EditJson), TAtlasUnopenedPolicy.OpenInEditor,
    TAtlasTestsStrings.Text(TAtlasTestsTextId.PropertyEditAction));
  if mOutcome.Error <> '' then
  begin
    FTests.Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.PropertyRefused, [mOutcome.Error]));
    Exit;
  end;
  FTests.Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.PropertyWritten,
    [mApplied.Method, ExtractFileName(TLspUris.ToPath(mApplied.Uri))]));
end;

end.
