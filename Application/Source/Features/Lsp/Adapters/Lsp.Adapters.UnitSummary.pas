/// <summary>Befehl atlas.server.unitSummary (#2571): korrigierbare und in der Baseline erfasste Befunde einer
/// geöffneten Datei für die Leiste im Editor.</summary>
/// <remarks>
/// Befehl atlas.server.unitSummary (#2571): Überblick über die Befunde einer geöffneten Datei für die Leiste im
/// Editor. Die Zahlen der Fehler, Warnungen und Hinweise kennt das Plugin aus der Diagnose; der Server liefert die
/// beiden, die es nicht kennt. Argument: [uri] oder [{ "uri": … }]; Antwort:
///   { "uri": …, "version": n, "ready": true, "fixable": n, "baselined": n }
/// fixable: wie viele der angezeigten Treffer die Code-Aktion source.fixAll korrigiert (dieselbe Auswahl wie die
/// Aktion, überlappende Korrekturen zählen einmal); baselined: wie viele Treffer die Baseline für diese Datei abzieht.
/// Ohne abgelegte Treffer zum aktuellen Text (die Prüfung läuft noch) oder ohne die Datei steht "ready": false; der
/// Befehl rechnet nie selbst, sondern liest, was die Diagnose abgelegt hat.</remarks>
unit Lsp.Adapters.UnitSummary;

interface

uses
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.JsonRpc.Contract.Commands,
  Lsp.Contract;

type
  TLspUnitSummary = class(TInterfacedObject, IServerCommandFeature)
  public const
    cCommand = 'atlas.server.unitSummary';
  private
    FStore: IDocumentStore;
    FRules: ILspRuleActions;
  public
    /// <summary>AStore liefert die geöffneten Dokumente; ARules (nil = ohne Regeln) die Treffer und die Baseline.
    /// </summary>
    constructor Create(const AStore: IDocumentStore; const ARules: ILspRuleActions);
    /// <summary>Meldet den Befehl nebenläufig an: Er liest nur abgelegte Treffer und wartet so nicht hinter einem
    /// Neuladen.</summary>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
    /// <summary>Antwort wie im Kopf beschrieben; der Aufrufer übernimmt das Objekt.</summary>
    function Execute(const AArguments: TJSONArray): TJSONValue;
  end;

implementation

uses
  System.Generics.Collections;

/// <summary>Uri aus dem ersten Argument: Text oder Objekt mit "uri"; '' ohne.</summary>
function UriOf(const AArguments: TJSONArray): string;
var
  mFirst: TJSONValue;
begin
  Result := '';
  if (AArguments = nil) or (AArguments.Count = 0) then
  begin
    Exit;
  end;
  mFirst := AArguments.Items[0];
  if mFirst is TJSONObject then
  begin
    Result := TJSONObject(mFirst).GetValue<string>('uri', '');
  end
  else if mFirst is TJSONString then
  begin
    Result := TJSONString(mFirst).Value;
  end;
end;

constructor TLspUnitSummary.Create(const AStore: IDocumentStore; const ARules: ILspRuleActions);
begin
  inherited Create;
  FStore := AStore;
  FRules := ARules;
end;

procedure TLspUnitSummary.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
begin
  ARegistrar.RegisterConcurrent(cCommand, Execute);
end;

function TLspUnitSummary.Execute(const AArguments: TJSONArray): TJSONValue;
var
  mUri: string;
  mDocument: ITextDocument;
  mFixable, mBaselined: Integer;
  mReady: Boolean;
  mAnswer: TJSONObject;
begin
  mUri := UriOf(AArguments);
  mFixable := 0;
  mBaselined := 0;
  mReady := (FRules <> nil) and (mUri <> '') and FStore.TryGet(mUri, mDocument) and
    FRules.ForDocument(mUri, nil).UnitSummary(mDocument, mFixable, mBaselined);
  mAnswer := TJSONObject.Create;
  mAnswer.AddPair('uri', mUri);
  mAnswer.AddPair('ready', TJSONBool.Create(mReady));
  if mReady then
  begin
    mAnswer.AddPair('version', TJSONNumber.Create(mDocument.Version));
    mAnswer.AddPair('fixable', TJSONNumber.Create(mFixable));
    mAnswer.AddPair('baselined', TJSONNumber.Create(mBaselined));
  end;
  Result := mAnswer;
end;

end.
