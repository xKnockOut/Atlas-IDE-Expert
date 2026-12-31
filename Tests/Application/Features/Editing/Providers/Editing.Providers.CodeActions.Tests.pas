unit Editing.Providers.CodeActions.Tests;

// Tests für die Code-Aktionen, die Editing dem Sprachserver anbietet: Schalter aus refactoring, uses-Aktionen nur
// mit Umfeld, uses aufräumen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TEditingCodeActionsProviderTests = class
  public
    [Test]
    procedure StructureFollowsClassActionsSwitch;
    [Test]
    procedure UsesActionsNeedContext;
    /// <summary>„Unit einbinden“ nimmt die weiter gefasste Suche Suggesting, ohne sie Declaring (#4020).</summary>
    [Test]
    procedure MissingUnitsPreferSuggesting;
    [Test]
    procedure OrganizeImportsRemovesDuplicates;
    /// <summary>Alt+Enter auf einem unbekannten Bezeichner (#3566): dieselben Anlege-Aktionen wie das Popup, mit
    /// Typ; auch mit dem Cursor am Anfang des Namens. Ohne Index keine.</summary>
    [Test]
    procedure UnknownsOfferDeclarations;
    /// <summary>Ob eine Eigenschaft nur lesbar ist, sagt der Stand im Editor, nicht der auf der Platte (#4590).</summary>
    [Test]
    procedure SwapReadsPropertyFromOpenDocument;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.CodeActions.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Semantics.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Extractor,
  Editing.Contract.CodeActions,
  Atlas.Tests.SlashHost,
  Editing.Composition;

const
  cLB = #13#10;
  cClassText =
    'unit Haupt;' + cLB +
    'interface' + cLB +
    'type' + cLB +
    '  TKunde = class' + cLB +
    '  public' + cLB +
    '    property Name: string;' + cLB +
    '  end;' + cLB +
    'implementation' + cLB +
    'end.';
  cUsesText =
    'unit Haupt;' + cLB +
    'interface' + cLB +
    'uses' + cLB +
    '  Vcl.Grids, Vcl.Dialogs;' + cLB +
    'implementation' + cLB +
    'end.';
  cDuplicateText =
    'unit Haupt;' + cLB +
    'interface' + cLB +
    'uses' + cLB +
    '  System.SysUtils, System.SysUtils;' + cLB +
    'implementation' + cLB +
    'end.';

  cUnknownText =
    'unit Haupt;' + cLB +
    'interface' + cLB +
    'type' + cLB +
    '  TCustomer = class' + cLB +
    '    Vip: Boolean;' + cLB +
    '  end;' + cLB +
    'implementation' + cLB +
    'function DiscountFor(ACustomer: TCustomer): Double;' + cLB +
    'begin' + cLB +
    '  if ACustomer.Vip then' + cLB +
    '    Result := VipDiscount' + cLB +       // 10
    '  else' + cLB +
    '    Result := 0;' + cLB +
    'end;' + cLB +
    'end.';

function Titles(const AActions: TArray<TCodeAction>): string;
var
  mAction: TCodeAction;
begin
  Result := '';
  for mAction in AActions do
  begin
    Result := Result + mAction.Title + '|';
  end;
end;

function SiteAt(const AText: string; ATree: TSyntaxTree; ALine: Integer): TCodeActionSite;
begin
  Result := Default(TCodeActionSite);
  Result.Uri := 'file:///C:/P/Haupt.pas';
  Result.Text := AText;
  Result.Tree := TSyntaxTree.HandleOf(ATree);
  Result.Range := TTextRange.Create(TTextPosition.Create(ALine, 0), TTextPosition.Create(ALine, 0));
  Result.Style := TFormatStyle.Default;
  Result.Refactoring := TRefactoringSettings.Default;
  Result.WantsEditing := True;
end;

/// <summary>Umgebung der Klassen-Aktionen: für jede Datei AEnvironment.</summary>
function EnvironmentOf(const AEnvironment: TEditingClassEnvironment): TEditingClassEnvironmentFunc;
var
  mEnvironment: TEditingClassEnvironment;
begin
  mEnvironment := AEnvironment;
  Result :=
    function(const AUri: string): TEditingClassEnvironment
    begin
      Result := mEnvironment;
    end;
end;

/// <summary>Umfeld, in dem Declaring die Unit Aus.Index nennt und mit ASuggesting Suggesting Aus.Bibliothek.</summary>
function MissingSettings(ASuggesting: Boolean): TEditingCodeActionSettings;
begin
  Result := Default(TEditingCodeActionSettings);
  Result.UsesContextFor :=
    function(const AUri: string; out AContext: TUsesContext): Boolean
    begin
      AContext := Default(TUsesContext);
      AContext.Info :=
        function(const AUnitName: string): TUsesUnitInfo
        begin
          Result := Default(TUsesUnitInfo);
        end;
      AContext.Declaring :=
        function(const AName: string): TArray<string>
        begin
          Result := TArray<string>.Create('Aus.Index');
        end;
      if ASuggesting then
      begin
        AContext.Suggesting :=
          function(const AName: string): TArray<string>
          begin
            Result := TArray<string>.Create('Aus.Bibliothek');
          end;
      end;
      Result := True;
    end;
end;

{ TEditingCodeActionsProviderTests }

procedure TEditingCodeActionsProviderTests.MissingUnitsPreferSuggesting;
var
  mTree: TSyntaxTree;
  mSite: TCodeActionSite;
begin
  mTree := TSyntaxTreeCache.Parse(cUnknownText);
  try
    mSite := SiteAt(cUnknownText, mTree, 10);
    // Cursor am Anfang von VipDiscount.
    mSite.Range := TTextRange.Create(TTextPosition.Create(10, 14), TTextPosition.Create(10, 14));
    Assert.IsTrue(Pos('Aus.Bibliothek', Titles(TEditingComposition.CodeActions(MissingSettings(True))
      .UsesActions(mSite))) > 0);
    Assert.IsTrue(Pos('Aus.Index', Titles(TEditingComposition.CodeActions(MissingSettings(False))
      .UsesActions(mSite))) > 0);
    mSite := Default(TCodeActionSite);
  finally
    mTree.Free;
  end;
end;

procedure TEditingCodeActionsProviderTests.StructureFollowsClassActionsSwitch;
var
  mActions: IEditingCodeActions;
  mTree: TSyntaxTree;
  mSite: TCodeActionSite;
begin
  mActions := TEditingComposition.CodeActions(Default(TEditingCodeActionSettings));
  mTree := TSyntaxTreeCache.Parse(cClassText);
  try
    mSite := SiteAt(cClassText, mTree, 5);
    Assert.IsTrue(Pos('Getter, Setter und Feld für Name erzeugen|', Titles(mActions.Structure(mSite))) > 0);
    mSite.Refactoring.ClassActions := False;
    Assert.AreEqual(0, Pos('Getter, Setter', Titles(mActions.Structure(mSite))));
    mSite := Default(TCodeActionSite);
  finally
    mTree.Free;
  end;
end;

procedure TEditingCodeActionsProviderTests.UsesActionsNeedContext;
var
  mSettings: TEditingCodeActionSettings;
  mTree: TSyntaxTree;
  mSite: TCodeActionSite;
begin
  mTree := TSyntaxTreeCache.Parse(cUsesText);
  try
    mSite := SiteAt(cUsesText, mTree, 3);
    // Cursor auf Vcl.Grids.
    mSite.Range := TTextRange.Create(TTextPosition.Create(3, 4), TTextPosition.Create(3, 4));
    Assert.AreEqual(0, Integer(Length(TEditingComposition.CodeActions(Default(TEditingCodeActionSettings))
      .UsesActions(mSite))), 'ohne Umfeld');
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
    Assert.IsTrue(Pos('Vcl.Grids entfernen|', Titles(TEditingComposition.CodeActions(mSettings)
      .UsesActions(mSite))) > 0);
    mSite := Default(TCodeActionSite);
  finally
    mTree.Free;
  end;
end;

procedure TEditingCodeActionsProviderTests.OrganizeImportsRemovesDuplicates;
var
  mActions: IEditingCodeActions;
  mTree: TSyntaxTree;
  mSite: TCodeActionSite;
  mAction: TCodeAction;
begin
  mActions := TEditingComposition.CodeActions(Default(TEditingCodeActionSettings));
  mTree := TSyntaxTreeCache.Parse(cDuplicateText);
  try
    mSite := SiteAt(cDuplicateText, mTree, 0);
    Assert.IsTrue(mActions.OrganizeImports(mSite, mAction));
    Assert.AreEqual(cOrganizeImportsKind, mAction.Kind);
    Assert.IsTrue(Length(mAction.Edits) > 0);
    mSite := Default(TCodeActionSite);
    mAction := Default(TCodeAction);
  finally
    mTree.Free;
  end;
end;

procedure TEditingCodeActionsProviderTests.UnknownsOfferDeclarations;
var
  mActions: IEditingCodeActions;
  mTree: TSyntaxTree;
  mSite: TCodeActionSite;
  mFound: string;
begin
  mActions := TEditingComposition.CodeActions(Default(TEditingCodeActionSettings));
  mTree := TSyntaxTreeCache.Parse(cUnknownText);
  try
    mSite := SiteAt(cUnknownText, mTree, 10);
    mSite.Range := TTextRange.Create(TTextPosition.Create(10, 14), TTextPosition.Create(10, 14));
    Assert.AreEqual(0, Integer(Length(mActions.Unknowns(mSite))), 'ohne Index');
    mSite.Index := TSymbolIndex.Create;
    // Cursor am Anfang von VipDiscount.
    mFound := Titles(mActions.Unknowns(mSite));
    Assert.AreEqual('Lokale Variable anlegen (VipDiscount: Double)|Konstante anlegen (VipDiscount = 0.0)|', mFound);
    // Mitten im Namen dasselbe; auf einem bekannten Namen nichts.
    mSite.Range := TTextRange.Create(TTextPosition.Create(10, 17), TTextPosition.Create(10, 17));
    Assert.AreEqual(mFound, Titles(mActions.Unknowns(mSite)));
    mSite.Range := TTextRange.Create(TTextPosition.Create(10, 6), TTextPosition.Create(10, 6));
    Assert.AreEqual('', Titles(mActions.Unknowns(mSite)));
    mSite := Default(TCodeActionSite);
  finally
    mTree.Free;
  end;
end;

procedure TEditingCodeActionsProviderTests.SwapReadsPropertyFromOpenDocument;
const
  cListe = 'unit Liste;'#10'interface'#10'type'#10'  TListe = class'#10'  public'#10 +
    '    property Count: Integer read FCount;'#10'  end;'#10'implementation'#10'end.';
  cFileName = 'C:\Fehlt\Liste.pas';
  cText = 'unit Haupt;'#10'interface'#10'implementation'#10'procedure P;'#10'begin'#10'  A := B;'#10 +
    '  N := Liste.Count;'#10'end;'#10'end.';
var
  mIndex: ISymbolIndex;
  mHost: TRecordingSlashHost;
  mSettings: TEditingCodeActionSettings;
  mEnvironment: TEditingClassEnvironment;
  mTree: TSyntaxTree;
  mSite: TCodeActionSite;
  mAction: TCodeAction;
  mEdit: TTextEdit;
  mNew: string;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText(cListe, cFileName, nil));
  mHost := TRecordingSlashHost.Create;
  mEnvironment := Default(TEditingClassEnvironment);
  mEnvironment.Host := mHost;
  mHost.Files := [cFileName + '=' + cListe];
  mSettings := Default(TEditingCodeActionSettings);
  mSettings.ClassEnvironmentFor := EnvironmentOf(mEnvironment);
  mTree := TSyntaxTreeCache.Parse(cText);
  try
    mSite := SiteAt(cText, mTree, 5);
    mSite.Index := mIndex;
    mSite.Range := TTextRange.Create(5, 0, 7, 0);
    mNew := '';
    for mAction in TEditingComposition.CodeActions(mSettings).Statements(mSite) do
    begin
      for mEdit in mAction.Edits do
      begin
        mNew := mNew + mEdit.NewText + #10;
      end;
    end;
  finally
    mTree.Free;
  end;
  Assert.AreEqual(0, Integer(Pos('Liste.Count := N', mNew)), mNew);
  Assert.IsTrue(Pos('// nicht umkehrbar', mNew) > 0, mNew);
end;

initialization
  TDUnitX.RegisterTestFixture(TEditingCodeActionsProviderTests);

end.
