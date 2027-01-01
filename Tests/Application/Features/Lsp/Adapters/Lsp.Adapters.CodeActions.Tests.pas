unit Lsp.Adapters.CodeActions.Tests;

// textDocument/codeAction über den Dispatcher (#42): try/finally und die
// Klassen-Aktionen kommen mit, refactoring.tryFinally und
// refactoring.classActions schalten sie ab. Die Aktionen aus Editing kommen wie in der Shell über
// TLspSourceActionsAdapter.

interface

uses
  DUnitX.TestFramework,
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.JsonRpc.Dispatcher,
  Editing.Contract.CodeActions,
  Lsp.Adapters.CodeActions,
  Atlas.Common.Semantics.Contract;

type
  [TestFixture]
  TLspCodeActionsTests = class
  private
    FStore: IDocumentStore;
    FActions: TLspCodeActions;
    FDispatcher: TJsonRpcDispatcher;
    FSettings: TRefactoringSettings;
    FId: Integer;
    /// <summary>Titel aller Aktionen in Zeile ALine, mit "|" getrennt.</summary>
    function Titles(const AText: string; ALine: Integer): string;
    /// <summary>Wie Titles mit eigenem context-Objekt der Anfrage (JSON).</summary>
    function TitlesIn(const AText: string; ALine: Integer; const AContextJson: string): string;
    /// <summary>Aktionen aus Editing mit ASettings, wie die Shell sie anmeldet.</summary>
    procedure UseSources(const ASettings: TEditingCodeActionSettings);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure OffersTryFinallyAndClassActions;
    [Test]
    procedure SettingsSwitchThemOff;
    [Test]
    procedure TryFinallyFollowsFormatStyle;
    /// <summary>#621: „X entfernen“ am uses-Eintrag mit data.tag; inaktive Zweige über DefinesFor.</summary>
    [Test]
    procedure UsesEntryActionsCarryTag;
    [Test]
    procedure MatchesRequestedKinds;
    /// <summary>Im uses-Abschnitt nur die uses-Aktionen: Klassen-, Anweisungs-, Deklarations- und Umbau-Aktionen
    /// entstehen dort nie, kosteten in großen Units aber Sekunden („Alle ungenutzten entfernen“ im Hover lief ins
    /// Zeitlimit).</summary>
    [Test]
    procedure UsesClauseAsksOnlyForUsesActions;
    /// <summary>Anlege-Aktionen für unbekannte Namen stehen vor den Korrekturen der Prüfregeln (#3566).</summary>
    [Test]
    procedure UnknownNameActionsComeFirst;
    /// <summary>Korrektur eines Befunds direkt nach der vorigen: Die Diagnose zum neuen Text läuft noch nicht. Die
    /// Glühbirne (triggerKind 2 oder ohne) zeigt dann keine Aktionen der Regeln; ausdrücklich aufgerufen
    /// (triggerKind 1) rechnet der Server sie selbst, statt „keine Korrektur“ melden zu lassen.</summary>
    [Test]
    procedure InvokedRequestComputesRuleFindings;
    /// <summary>Umbauten, die einen Merge-Konflikt überdecken, entfallen (try/finally löschte die andere Fassung oder
    /// rückte die Marken ein); an derselben Stelle ohne Konflikt und mit Konflikt anderswo gibt es sie.</summary>
    [Test]
    procedure DropsActionsThatTouchAConflict;
    /// <summary>Weitere Aktionen (ExtraActions) entfallen, wenn sie den Block oder eine andere Datei mit
    /// Konfliktmarken ändern.</summary>
    [Test]
    procedure DropsExtraActionsThatTouchAConflict;
    /// <summary>Die Korrekturen von merge-conflict-marker bleiben: Sie lösen den Block auf.</summary>
    [Test]
    procedure KeepsResolvingFixes;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Documents.Providers.DocumentStore,
  Atlas.Common.CodeActions.Contract,
  Atlas.Common.CodeActions.Json,
  Atlas.Tests.LspRules,
  Atlas.Common.Findings.Providers.Memo,
  Rules.Contract,
  Rules.Contract.CheckContext,
  Rules.Internals.Builtin.MergeConflicts,
  Lsp.Contract,
  Editing.Composition,
  Adapters.Lsp.SourceActions,
  Atlas.Common.Severity.Contract,
  Atlas.Common.Configuration.Contract;

const
  cLB = #13#10;
  cFileName = 'C:\P\Haupt.pas';
  cText =
    'unit Haupt;' + cLB +
    'interface' + cLB +
    'type' + cLB +
    '  TKunde = class' + cLB +
    '  public' + cLB +
    '    property Name: string;' + cLB +           // 5
    '  end;' + cLB +
    'implementation' + cLB +
    'procedure P;' + cLB +
    'var' + cLB +
    '  L: TList;' + cLB +
    'begin' + cLB +
    '  L := TList.Create;' + cLB +                 // 12
    '  L.Add(nil);' + cLB +
    'end;' + cLB +
    'end.';

type
  /// <summary>Ein Treffer je Lauf in Zeile 0.</summary>
  TFirstLineRule = class(TInterfacedObject, IRule)
  public
    function Descriptor: TRuleDescriptor;
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

function TFirstLineRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('erste-zeile', TRuleSeverity.Warning, 'Erste Zeile');
end;

procedure TFirstLineRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  AReport.Add(TTextRange.Create(0, 0, 0, 4), 'Treffer');
end;

{ TLspCodeActionsTests }

function TLspCodeActionsTests.Titles(const AText: string; ALine: Integer): string;
begin
  Result := TitlesIn(AText, ALine, '{"diagnostics":[]}');
end;

function TLspCodeActionsTests.TitlesIn(const AText: string; ALine: Integer; const AContextJson: string): string;
var
  mUri: string;
  mRequest, mResponse: TJSONObject;
  mItem: TJSONValue;
begin
  mUri := TDocumentUris.FromPath(cFileName);
  FStore.Close(mUri);
  FStore.Open(mUri, 'delphi', 1, AText);
  Inc(FId);
  mRequest := TJSONObject.ParseJSONValue('{"jsonrpc":"2.0","id":' + IntToStr(FId) +
    ',"method":"textDocument/codeAction","params":{"textDocument":{"uri":"' + mUri.Replace('\', '\\') +
    '"},"range":{"start":{"line":' + IntToStr(ALine) + ',"character":0},"end":{"line":' + IntToStr(ALine) +
    ',"character":0}},"context":' + AContextJson + '}}') as TJSONObject;
  try
    mResponse := FDispatcher.DispatchMessage(mRequest);
  finally
    mRequest.Free;
  end;
  Assert.IsNotNull(mResponse);
  try
    Assert.IsTrue(mResponse.GetValue('result') is TJSONArray, mResponse.ToJSON);
    Result := '';
    for mItem in TJSONArray(mResponse.GetValue('result')) do
    begin
      Result := Result + TJSONObject(mItem).GetValue<string>('title') + '|';
    end;
  finally
    mResponse.Free;
  end;
end;

procedure TLspCodeActionsTests.UseSources(const ASettings: TEditingCodeActionSettings);
begin
  FActions.SourceActions := TLspSourceActionsAdapter.Wrap(TEditingComposition.CodeActions(ASettings));
end;

procedure TLspCodeActionsTests.Setup;
begin
  FStore := TDocumentStore.Create;
  FSettings := TRefactoringSettings.Default;
  FId := 0;
  FActions := TLspCodeActions.Create(FStore, nil, TTestLspRules.PlainActions);
  FActions.RefactoringFor :=
    function(const AUri: string): TRefactoringSettings
    begin
      Result := FSettings;
    end;
  UseSources(Default(TEditingCodeActionSettings));
  FDispatcher := TJsonRpcDispatcher.Create;
  FActions.Attach(FDispatcher);
end;

procedure TLspCodeActionsTests.TearDown;
begin
  FDispatcher.Free;
  FActions.Free;
  FStore := nil;
  // Die Standardwerte enthalten Arrays und Texte (TRefactoringSettings.Default); blieben sie bis zum nächsten Setup
  // stehen, zählte der Leckmonitor sie dem ersten Test als Leck.
  FSettings := Default(TRefactoringSettings);
end;

procedure TLspCodeActionsTests.OffersTryFinallyAndClassActions;
var
  mFound: string;
begin
  mFound := Titles(cText, 12);
  Assert.IsTrue(Pos('try/finally mit L.Free ergänzen|', mFound) > 0, mFound);
  mFound := Titles(cText, 5);
  Assert.IsTrue(Pos('Getter, Setter und Feld für Name erzeugen|', mFound) > 0, mFound);
end;

procedure TLspCodeActionsTests.SettingsSwitchThemOff;
var
  mFound: string;
begin
  FSettings.TryFinally := False;
  FSettings.ClassActions := False;
  mFound := Titles(cText, 12);
  Assert.AreEqual(0, Pos('try/finally', mFound), mFound);
  mFound := Titles(cText, 5);
  Assert.AreEqual(0, Pos('Getter, Setter', mFound), mFound);
end;

procedure TLspCodeActionsTests.TryFinallyFollowsFormatStyle;
var
  mUri, mNewText: string;
  mRequest, mResponse: TJSONObject;
  mItem: TJSONValue;
  mEdits: TJSONArray;
begin
  FActions.FormatStyleFor :=
    function(const AUri: string): TFormatStyle
    begin
      Result := TFormatStyle.Default;
      Result.UseTabs := True;
    end;
  mUri := TDocumentUris.FromPath(cFileName);
  FStore.Open(mUri, 'delphi', 1, cText);
  mRequest := TJSONObject.ParseJSONValue('{"jsonrpc":"2.0","id":99,"method":"textDocument/codeAction","params":' +
    '{"textDocument":{"uri":"' + mUri.Replace('\', '\\') + '"},"range":{"start":{"line":12,"character":0},' +
    '"end":{"line":12,"character":0}},"context":{"diagnostics":[]}}}') as TJSONObject;
  try
    mResponse := FDispatcher.DispatchMessage(mRequest);
  finally
    mRequest.Free;
  end;
  try
    mNewText := '';
    for mItem in mResponse.GetValue<TJSONArray>('result') do
    begin
      if StartsText('try/finally', TJSONObject(mItem).GetValue<string>('title')) then
        // Der Schlüssel ist die URI mit Punkten; deshalb über das erste Paar statt über einen Pfad.
      begin
        mEdits := TJSONObject(mItem).GetValue<TJSONObject>('edit.changes').Pairs[0].JsonValue as TJSONArray;
        mNewText := TJSONObject(mEdits.Items[0]).GetValue<string>('newText');
      end;
    end;
    Assert.IsTrue(Pos('try' + cLB + #9'  L.Add(nil);', mNewText) > 0, mNewText);
  finally
    mResponse.Free;
  end;
end;

procedure TLspCodeActionsTests.UsesEntryActionsCarryTag;
const
  cUsesText = 'unit Haupt;' + cLB + 'interface' + cLB + 'uses' + cLB + '  Vcl.Grids, Vcl.Menus, {$IFDEF X}Vcl.Forms, {$ENDIF}Vcl.Dialogs;' +
    cLB + 'implementation' + cLB + 'end.';
var
  mSettings: TEditingCodeActionSettings;
  mUri, mTags: string;
  mRequest, mResponse: TJSONObject;
  mItem, mData: TJSONValue;
begin
  mSettings := Default(TEditingCodeActionSettings);
  mSettings.UsesContextFor :=
    function(const AUri: string; out AContext: TUsesContext): Boolean
    begin
      AContext := Default(TUsesContext);
      AContext.Info :=
        function(const AUnitName: string): TUsesUnitInfo
        begin
          Result := Default(TUsesUnitInfo);
          // Vcl.Dialogs kennt der Index nicht.
          Result.Known := not SameText(AUnitName, 'Vcl.Dialogs');
        end;
      Result := True;
    end;
  // Projekt ohne X: der Zweig mit Vcl.Forms ist inaktiv.
  mSettings.DefinesFor :=
    function(const AUri: string; out ADefines: TArray<string>): Boolean
    begin
      ADefines := ['DEBUG'];
      Result := True;
    end;
  UseSources(mSettings);
  mUri := TDocumentUris.FromPath(cFileName);
  FStore.Open(mUri, 'delphi', 1, cUsesText);
  mRequest := TJSONObject.ParseJSONValue('{"jsonrpc":"2.0","id":7,"method":"textDocument/codeAction","params":' +
    '{"textDocument":{"uri":"' + mUri.Replace('\', '\\') + '"},"range":{"start":{"line":3,"character":4},' +
    '"end":{"line":3,"character":4}},"context":{"diagnostics":[]}}}') as TJSONObject;
  try
    mResponse := FDispatcher.DispatchMessage(mRequest);
  finally
    mRequest.Free;
  end;
  try
    mTags := '';
    for mItem in mResponse.GetValue<TJSONArray>('result') do
    begin
      mData := TJSONObject(mItem).GetValue('data');
      if mData is TJSONObject then
      begin
        mTags := mTags + TJSONObject(mItem).GetValue<string>('title') + '=' + TJSONObject(mData).GetValue<string>('tag') +
          '|';
      end;
    end;
    // X fehlt: Vcl.Forms zählt nicht, also zwei ungenutzte (Vcl.Grids, Vcl.Menus).
    Assert.AreEqual('Vcl.Grids entfernen=uses.remove|Alle ungenutzten uses entfernen (2)=uses.removeAll|', mTags);
  finally
    mResponse.Free;
  end;
end;

type
  /// <summary>Leere Aktionen, die zählt, welche Teile der Builder fragt.</summary>
  TCountingSources = class(TInterfacedObject, ILspSourceActions)
  private
    FAsked: string;
  public
    function Structure(const ASite: TCodeActionSite): TArray<TCodeAction>;
    function MissingBodies(const ASite: TCodeActionSite; out AAction: TCodeAction): Boolean;
    function Statements(const ASite: TCodeActionSite): TArray<TCodeAction>;
    function UsesActions(const ASite: TCodeActionSite): TArray<TCodeAction>;
    function Declarations(const ASite: TCodeActionSite): TArray<TCodeAction>;
    function OrganizeImports(const ASite: TCodeActionSite; out AAction: TCodeAction): Boolean;
    function Unknowns(const ASite: TCodeActionSite): TArray<TCodeAction>;
    property Asked: string read FAsked write FAsked;
  end;

function TCountingSources.Structure(const ASite: TCodeActionSite): TArray<TCodeAction>;
begin
  FAsked := FAsked + 'Structure|';
  Result := nil;
end;

function TCountingSources.MissingBodies(const ASite: TCodeActionSite; out AAction: TCodeAction): Boolean;
begin
  FAsked := FAsked + 'MissingBodies|';
  AAction := Default(TCodeAction);
  Result := False;
end;

function TCountingSources.Statements(const ASite: TCodeActionSite): TArray<TCodeAction>;
begin
  FAsked := FAsked + 'Statements|';
  Result := nil;
end;

function TCountingSources.UsesActions(const ASite: TCodeActionSite): TArray<TCodeAction>;
begin
  FAsked := FAsked + 'Uses|';
  Result := nil;
end;

function TCountingSources.Declarations(const ASite: TCodeActionSite): TArray<TCodeAction>;
begin
  FAsked := FAsked + 'Declarations|';
  Result := nil;
end;

function TCountingSources.OrganizeImports(const ASite: TCodeActionSite; out AAction: TCodeAction): Boolean;
begin
  FAsked := FAsked + 'Organize|';
  AAction := Default(TCodeAction);
  Result := False;
end;

function TCountingSources.Unknowns(const ASite: TCodeActionSite): TArray<TCodeAction>;
begin
  FAsked := FAsked + 'Unknowns|';
  SetLength(Result, 1);
  Result[0] := Default(TCodeAction);
  Result[0].Title := 'Anlegen';
  Result[0].Kind := cQuickFixKind;
end;

procedure TLspCodeActionsTests.UsesClauseAsksOnlyForUsesActions;
const
  cUsesText = 'unit Haupt;' + cLB + 'interface' + cLB + 'uses' + cLB + '  Vcl.Grids, Vcl.Menus;' + cLB +
    'implementation' + cLB + 'procedure P;' + cLB + 'begin' + cLB + 'end;' + cLB + 'end.';
var
  mSources: TCountingSources;
  mKeep: ILspSourceActions;
  mExtras: Integer;
begin
  mSources := TCountingSources.Create;
  mKeep := mSources;
  mExtras := 0;
  FActions.SourceActions := mKeep;
  FActions.ExtraActions :=
    function(const AUri: string; const ARange: TTextRange): TArray<TJSONObject>
    begin
      Inc(mExtras);
      Result := nil;
    end;
  // Cursor auf Vcl.Menus.
  Titles(cUsesText, 3);
  Assert.AreEqual('Uses|', mSources.Asked);
  Assert.AreEqual(0, mExtras);
  // Im Rumpf von P fragt er alles.
  mSources.Asked := '';
  Titles(cUsesText, 7);
  Assert.AreEqual('MissingBodies|Uses|Unknowns|Structure|Statements|Declarations|', mSources.Asked);
  Assert.AreEqual(1, mExtras);
  FActions.SourceActions := nil;
  FActions.ExtraActions := nil;
  mKeep := nil;
end;

procedure TLspCodeActionsTests.UnknownNameActionsComeFirst;
var
  mSources: TCountingSources;
  mKeep: ILspSourceActions;
  mFound: string;
begin
  mSources := TCountingSources.Create;
  mKeep := mSources;
  FActions.SourceActions := mKeep;
  mFound := Titles(cText, 12);
  Assert.AreEqual(1, Pos('Anlegen|', mFound), mFound);
  Assert.IsTrue(Pos('try/finally mit L.Free ergänzen|', mFound) > 0, mFound);
  FActions.SourceActions := nil;
  mKeep := nil;
end;

procedure TLspCodeActionsTests.MatchesRequestedKinds;
begin
  Assert.IsTrue(TLspCodeActions.KindRequested(cFixAllKind, nil));
  Assert.IsTrue(TLspCodeActions.KindRequested(cFixAllKind, ['source']));
  Assert.IsTrue(TLspCodeActions.KindRequested(cOrganizeImportsKind, ['source.organizeImports']));
  Assert.IsFalse(TLspCodeActions.KindRequested(cFixAllKind, ['source.organizeImports']));
  Assert.IsFalse(TLspCodeActions.KindRequested(cQuickFixKind, ['source']));
  Assert.IsFalse(TLspCodeActions.KindRequested('sourceX', ['source']));
end;

procedure TLspCodeActionsTests.InvokedRequestComputesRuleFindings;
var
  mRule: IRule;
  mContext: TRuleCheckContext;
begin
  mRule := TFirstLineRule.Create;
  mContext := Default(TRuleCheckContext);
  mContext.Rules := [mRule];
  mContext.Settings := TServerSettings.Default;
  mContext.RelativePath := 'Haupt.pas';
  mContext.FileName := cFileName;
  mContext.Memo := TRuleFindingsMemo.Create;
  FDispatcher.Free;
  FActions.Free;
  FActions := TLspCodeActions.Create(FStore, nil, TTestLspRules.Actions(TTestLspRules.Fixed(mContext)));
  FDispatcher := TJsonRpcDispatcher.Create;
  FActions.Attach(FDispatcher);
  Assert.IsFalse(ContainsText(TitlesIn(cText, 0, '{"diagnostics":[],"triggerKind":2}'), 'erste-zeile'));
  Assert.IsFalse(ContainsText(Titles(cText, 0), 'erste-zeile'));
  Assert.IsTrue(ContainsText(TitlesIn(cText, 0, '{"diagnostics":[],"triggerKind":1}'), 'erste-zeile'));
end;

const
  /// <summary>Block im then-Zweig (Zeilen 5 bis 9), darunter ein if ohne Konflikt (Zeile 14).</summary>
  cConflictText = 'unit Haupt;' + cLB + 'interface' + cLB + 'implementation' + cLB +
    'procedure P(A, B: Integer);' + cLB + 'begin' + cLB + '  if A > B then' + cLB + '  begin' + cLB + '%s' + '    Inc(A);' + cLB + '%s' + '  end' + cLB +
    '  else' + cLB + '  begin' + cLB + '    Inc(B);' + cLB + '  end;' + cLB + 'end;' + cLB + 'end.';
  cOwnMarker = '<<<<<<< HEAD' + cLB;
  cOtherVersion = '=======' + cLB + '    Dec(A, 2);' + cLB + '>>>>>>> feature' + cLB;

/// <summary>Weitere Aktion ATitle, die in der Datei AFileName die Zeile ALine löscht.</summary>
function ExtraAction(const ATitle, AFileName: string; ALine: Integer): TJSONObject;
var
  mAction: TCodeAction;
begin
  mAction := Default(TCodeAction);
  mAction.Title := ATitle;
  mAction.Edits := [TTextEdit.Create(TTextRange.Create(ALine, 0, ALine + 1, 0), '')];
  Result := TCodeActionsJson.ActionToJson(TDocumentUris.FromPath(AFileName), mAction);
end;

procedure TLspCodeActionsTests.DropsActionsThatTouchAConflict;
const
  cTryFinally = 'try/finally mit L.Free ergänzen';
  cAdd = '  L.Add(nil);' + cLB;
begin
  Assert.IsTrue(ContainsText(Titles(cText, 12), cTryFinally), 'Ohne Konflikt');
  Assert.IsFalse(ContainsText(Titles(cText.Replace(cAdd, cOwnMarker + cAdd + cOtherVersion), 12), cTryFinally),
    'Mit Konflikt');
  Assert.IsTrue(ContainsText(Titles(cText + cLB + cOwnMarker + cOtherVersion, 12), cTryFinally),
    'Konflikt an anderer Stelle');
end;

procedure TLspCodeActionsTests.DropsExtraActionsThatTouchAConflict;
begin
  FActions.ReadText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := True;
      AText := '';
      if AFileName.EndsWith('Konflikt.pas') then
      begin
        AText := cOwnMarker + cOtherVersion;
      end;
    end;
  FActions.ExtraActions :=
    function(const AUri: string; const ARange: TTextRange): TArray<TJSONObject>
    begin
      Result := [ExtraAction('Im Block', cFileName, 8), ExtraAction('Daneben', cFileName, 3),
        ExtraAction('Andere Datei', 'C:\P\Konflikt.pas', 0), ExtraAction('Saubere Datei', 'C:\P\Sauber.pas', 0)];
    end;
  FActions.SourceActions := nil;
  Assert.AreEqual('Daneben|Saubere Datei|', Titles(Format(cConflictText, [cOwnMarker, cOtherVersion]), 5));
  FActions.ExtraActions := nil;
  FActions.ReadText := nil;
end;

procedure TLspCodeActionsTests.KeepsResolvingFixes;
var
  mRule: IRule;
  mContext: TRuleCheckContext;
  mFound: string;
begin
  mRule := TMergeConflictMarkerRule.Create;
  mContext := Default(TRuleCheckContext);
  mContext.Rules := [mRule];
  mContext.Settings := TServerSettings.Default;
  mContext.RelativePath := 'Haupt.pas';
  mContext.FileName := cFileName;
  mContext.Memo := TRuleFindingsMemo.Create;
  FDispatcher.Free;
  FActions.Free;
  FActions := TLspCodeActions.Create(FStore, nil, TTestLspRules.Actions(TTestLspRules.Fixed(mContext)));
  FDispatcher := TJsonRpcDispatcher.Create;
  FActions.Attach(FDispatcher);
  mFound := TitlesIn(Format(cConflictText, [cOwnMarker, cOtherVersion]), 8, '{"diagnostics":[],"triggerKind":1}');
  Assert.IsTrue(ContainsText(mFound, 'Meine Fassung nehmen'), mFound);
  Assert.IsTrue(ContainsText(mFound, 'Andere Fassung nehmen'), mFound);
end;

initialization
  TDUnitX.RegisterTestFixture(TLspCodeActionsTests);

end.
