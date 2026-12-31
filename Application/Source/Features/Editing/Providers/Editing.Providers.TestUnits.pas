/// <summary>Umsetzung von IEditingTestUnits über TTestUnitsProtocol und das Umfeld je Datei.</summary>
unit Editing.Providers.TestUnits;

interface

uses
  System.JSON,
  Editing.Contract,
  Editing.Contract.TestUnits,
  Editing.Internals.TestFromDebug.Protocol,
  Editing.Internals.TestUnits.Contexts,
  Editing.Internals.TestUnits.Protocol;

type
  /// <summary>Testunits über Dokumente, Index und Arbeitsbereiche des Hosts.</summary>
  TEditingTestUnitsProvider = class(TInterfacedObject, IEditingTestUnits)
  private
    FContexts: TTestUnitContexts;
    FTestUnits: TTestUnitsProtocol;
    /// <summary>Test aus dem Debug-Halt (#1873) über FTestUnits.</summary>
    FFromDebug: TTestFromDebugProtocol;
  public
    /// <summary>Testunits mit den Diensten AServices.</summary>
    constructor Create(const AServices: TEditingTestUnitServices);
    destructor Destroy; override;
    /// <inheritdoc/>
    function TestProgram(const AUri: string; out AProgram: TEditingTestProgram): Boolean;
    /// <inheritdoc/>
    function SlashTarget(const AUri, AText: string; out ATarget: TSlashTestUnit): Boolean;
    /// <inheritdoc/>
    function Actions(const AUri: string; ALine: Integer): TArray<TJSONObject>;
    /// <inheritdoc/>
    function Counterpart(const AArguments: TJSONArray): TJSONValue;
    /// <inheritdoc/>
    function TestFromDebugStop(const AArguments: TJSONArray): TJSONValue;
    /// <inheritdoc/>
    function BoundaryTests(const AArguments: TJSONArray): TJSONValue;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Localization.Texts,
  Editing.Internals.BoundaryTests.Protocol;

type
{$SCOPEDENUMS ON}
  /// <summary>Gründe, warum /test keine Testunit findet.</summary>
  TEditingTestTargetText = (NoWorkspace, NoUnit, IsTest);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TEditingTestTargetText] of TAtlasText = (
    (De: 'Datei gehört zu keinem Arbeitsbereich'; En: 'File belongs to no workspace'),
    (De: 'Die Datei ist keine Unit'; En: 'The file is not a unit'),
    (De: 'Die Datei ist selbst eine Testunit'; En: 'The file is a test unit itself'));

/// <summary>AContexts als Funktion. Closure: Free Pascal bricht ab, wenn eine Methode einer Klasse aus einer anderen
/// Unit als Referenz geht.</summary>
function ContextsOf(AContexts: TTestUnitContexts): TTestUnitContextProvider;
begin
  Result :=
    function(const AUri: string; out AContext: TTestUnitContext): Boolean
    begin
      Result := AContexts.ContextFor(AUri, AContext);
    end;
end;

{ TEditingTestUnitsProvider }

constructor TEditingTestUnitsProvider.Create(const AServices: TEditingTestUnitServices);
begin
  inherited Create;
  FContexts := TTestUnitContexts.Create(AServices);
  FTestUnits := TTestUnitsProtocol.Create(AServices.Documents, ContextsOf(FContexts));
  FFromDebug := TTestFromDebugProtocol.Create(FTestUnits);
end;

destructor TEditingTestUnitsProvider.Destroy;
begin
  FreeAndNil(FFromDebug);
  FreeAndNil(FTestUnits);
  FreeAndNil(FContexts);
  inherited;
end;

function TEditingTestUnitsProvider.TestProgram(const AUri: string; out AProgram: TEditingTestProgram): Boolean;
var
  mContext: TTestUnitContext;
begin
  AProgram := Default(TEditingTestProgram);
  Result := FContexts.ContextFor(AUri, mContext);
  if Result then
  begin
    AProgram.FileName := mContext.TestProgram;
    AProgram.Pattern := mContext.Settings.Pattern;
  end;
end;

function TEditingTestUnitsProvider.SlashTarget(const AUri, AText: string; out ATarget: TSlashTestUnit): Boolean;
var
  mContext: TTestUnitContext;
  mTarget: TTestUnitTarget;
begin
  ATarget := Default(TSlashTestUnit);
  if not FContexts.ContextFor(AUri, mContext) then
  begin
    ATarget.Reason := cTexts[TEditingTestTargetText.NoWorkspace].Text;
    Result := False;
    Exit;
  end;
  mTarget := TTestUnitsProtocol.Resolve(TDocumentUris.ToPath(AUri), AText, -1, mContext);
  ATarget.UnitName := mTarget.Counterpart;
  ATarget.TestProgram := mContext.TestProgram;
  if mTarget.UnitName = '' then
  begin
    ATarget.Reason := cTexts[TEditingTestTargetText.NoUnit].Text;
  end
  else if mTarget.IsTest then
  begin
    ATarget.Reason := cTexts[TEditingTestTargetText.IsTest].Text;
  end
  else if mTarget.CounterpartFile <> '' then
  begin
    ATarget.FileName := mTarget.CounterpartFile;
    ATarget.Exists := True;
  end
  else if mTarget.CanCreate then
  begin
    ATarget.FileName := mTarget.NewFile;
  end
  else
  begin
    ATarget.Reason := mTarget.Reason;
  end;
  Result := ATarget.Reason = '';
end;

function TEditingTestUnitsProvider.Actions(const AUri: string; ALine: Integer): TArray<TJSONObject>;
begin
  Result := FTestUnits.Actions(AUri, ALine);
end;

function TEditingTestUnitsProvider.Counterpart(const AArguments: TJSONArray): TJSONValue;
begin
  Result := FTestUnits.Execute(AArguments);
end;

function TEditingTestUnitsProvider.TestFromDebugStop(const AArguments: TJSONArray): TJSONValue;
begin
  Result := FFromDebug.Execute(AArguments);
end;

function TEditingTestUnitsProvider.BoundaryTests(const AArguments: TJSONArray): TJSONValue;
begin
  Result := TBoundaryTestsProtocol.Execute(FTestUnits, AArguments);
end;

initialization
  TAtlasTextTables.Add('Editing.Providers.TestUnits', cTexts);

end.
