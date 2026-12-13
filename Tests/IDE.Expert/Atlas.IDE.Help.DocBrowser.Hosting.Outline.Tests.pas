unit Atlas.IDE.Help.DocBrowser.Hosting.Outline.Tests;

// Navigation im Fenster „Atlas-Doku“ (#2430) ohne VCL: Verlauf (Zurück, Vor), Baum mit Filtern „Nur undokumentiert“
// und Sichtbarkeit, Weg zur Seite, Auflösung von Verweisen und die gesetzte Seite mit Verweisen auf Mitglieder.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Help.DocBrowser.Hosting.Outline;

type
  [TestFixture]
  [Category('Atlas.IDE.Help')]
  TAtlasDocHistoryTests = class
  public
    [Test]
    procedure BackAndForward;
    [Test]
    procedure NewPageDropsForward;
    [Test]
    procedure SamePageTwiceIsOneEntry;
    [Test]
    procedure KeepsAtMostMaxEntries;
    [Test]
    procedure AddressParentAndKey;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Help')]
  TAtlasDocOutlineTests = class
  private
    FOutline: TAtlasDocOutline;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure UnitsAndStatus;
    [Test]
    procedure ChildrenNeedPage;
    [Test]
    procedure VisibilityFiltersMembers;
    [Test]
    procedure OnlyUndocumented;
    [Test]
    procedure PathFromUnit;
    [Test]
    procedure ResolvesLinks;
    [Test]
    procedure FindsNodeForSource;
    /// <summary>Ein Projekt: flach; zwei Projekte: Projekte oben mit ihren Units, gemeinsame unter jedem; Filter
    /// blendet Projekte ohne undokumentierte Unit aus.</summary>
    [Test]
    procedure GroupsByProject;
    /// <summary>Ordneransicht (#3885) ohne Projekte: Ordner aus den Pfaden (/ und \) oben, Units gekürzt darunter,
    /// Units ohne Datei unter „(ohne Ordner)“; der Filter blendet vollständige Ordner aus.</summary>
    [Test]
    procedure FoldersByPath;
    /// <summary>Ordneransicht mit zwei Projekten: Ordner unter jedem Projekt, Knoten je Projekt eindeutig.</summary>
    [Test]
    procedure FoldersUnderProjects;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Help')]
  TAtlasDocSheetTests = class
  public
    [Test]
    procedure SignatureAndSummaryFirst;
    [Test]
    procedure MembersAreReferences;
    [Test]
    procedure UndocumentedAndInherited;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Documentation.Contract,
  Atlas.IDE.Help.DocBrowser.Contract,
  Atlas.IDE.Help.DocBrowser.Hosting.History,
  Atlas.IDE.Help.DocBrowser.Hosting.Texts,
  Atlas.IDE.Help.DocBrowser.Hosting.Sheet;

function Address(const AUnitName, APath: string): TAtlasDocAddress;
begin
  Result := TAtlasDocAddress.Create(AUnitName, APath);
end;

function Item(const AName, AKind, ASummary, AVisibility: string; ALine: Integer): TAtlasDocItem;
begin
  Result := Default(TAtlasDocItem);
  Result.Name := AName;
  Result.Kind := AKind;
  Result.Summary := ASummary;
  Result.Visibility := AVisibility;
  Result.Line := ALine;
end;

function UnitEntry(const AName: string; ATotal, ADocumented: Integer): TAtlasDocUnitEntry;
begin
  Result := Default(TAtlasDocUnitEntry);
  Result.Name := AName;
  Result.FileName := AName + '.pas';
  Result.Total := ATotal;
  Result.Documented := ADocumented;
  Result.Percent := 100 * ADocumented / ATotal;
end;

function ProjectEntry(const AName: string; const AUnits: TArray<string>; APercent: Double): TAtlasDocProjectEntry;
begin
  Result := Default(TAtlasDocProjectEntry);
  Result.FileName := 'C:\' + AName + '\' + AName + '.dproj';
  Result.Name := AName;
  Result.Units := AUnits;
  Result.Percent := APercent;
  Result.Total := 1;
end;

function UnitPage: TAtlasDocPage;
begin
  Result := Default(TAtlasDocPage);
  Result.Kind := 'unit';
  Result.Name := 'Basis';
  Result.UnitName := 'Basis';
  Result.FileName := 'Basis.pas';
  Result.Types := [Item('TBasis', 'class', 'Basis.', '', 5), Item('TFarbe', 'enum', '', '', 3)];
  Result.Routines := [Item('Hilfe', 'function', 'Hilft.', '', 20)];
end;

function TypePage: TAtlasDocPage;
begin
  Result := Default(TAtlasDocPage);
  Result.Kind := 'class';
  Result.Name := 'TBasis';
  Result.UnitName := 'Basis';
  Result.FileName := 'Basis.pas';
  Result.Line := 5;
  Result.Signature := 'TBasis = class';
  Result.Members := [Item('Lade', 'function', 'Lädt.', 'public', 9), Item('Leer', 'procedure', '', 'public', 10),
    Item('Intern', 'procedure', '', 'protected', 11), Item('Geheim', 'procedure', '', 'private', 12)];
end;

{ TAtlasDocHistoryTests }

procedure TAtlasDocHistoryTests.BackAndForward;
var
  mHistory: TAtlasDocHistory;
  mAddress: TAtlasDocAddress;
begin
  mHistory := TAtlasDocHistory.Create;
  try
    Assert.IsFalse(mHistory.CanGoBack);
    mHistory.Visit(Address('Basis', ''));
    mHistory.Visit(Address('Basis', 'TBasis'));
    mHistory.Visit(Address('Basis', 'TBasis.Lade'));
    Assert.IsTrue(mHistory.GoBack(mAddress));
    Assert.AreEqual('TBasis', mAddress.Path);
    Assert.IsTrue(mHistory.GoBack(mAddress));
    Assert.AreEqual('', mAddress.Path);
    Assert.IsFalse(mHistory.GoBack(mAddress), 'Anfang');
    Assert.IsTrue(mHistory.GoForward(mAddress));
    Assert.AreEqual('TBasis', mAddress.Path);
    Assert.IsTrue(mHistory.CanGoForward);
    Assert.AreEqual('TBasis', mHistory.Current.Path);
  finally
    mHistory.Free;
  end;
end;

procedure TAtlasDocHistoryTests.NewPageDropsForward;
var
  mHistory: TAtlasDocHistory;
  mAddress: TAtlasDocAddress;
begin
  mHistory := TAtlasDocHistory.Create;
  try
    mHistory.Visit(Address('Basis', 'A'));
    mHistory.Visit(Address('Basis', 'B'));
    mHistory.GoBack(mAddress);
    mHistory.Visit(Address('Basis', 'C'));
    Assert.IsFalse(mHistory.CanGoForward, 'B ist weg');
    Assert.AreEqual(2, Integer(mHistory.Count));
    Assert.IsTrue(mHistory.GoBack(mAddress));
    Assert.AreEqual('A', mAddress.Path);
  finally
    mHistory.Free;
  end;
end;

procedure TAtlasDocHistoryTests.SamePageTwiceIsOneEntry;
var
  mHistory: TAtlasDocHistory;
begin
  mHistory := TAtlasDocHistory.Create;
  try
    mHistory.Visit(Address('Basis', 'TBasis'));
    mHistory.Visit(Address('basis', 'tbasis'));
    mHistory.Visit(Default(TAtlasDocAddress));
    Assert.AreEqual(1, Integer(mHistory.Count));
  finally
    mHistory.Free;
  end;
end;

procedure TAtlasDocHistoryTests.KeepsAtMostMaxEntries;
var
  mHistory: TAtlasDocHistory;
  mIndex: Integer;
  mSteps: Integer;
  mAddress: TAtlasDocAddress;
begin
  mHistory := TAtlasDocHistory.Create;
  try
    for mIndex := 1 to TAtlasDocHistory.cMaxEntries + 5 do
    begin
      mHistory.Visit(Address('Basis', 'P' + IntToStr(mIndex)));
    end;
    Assert.AreEqual(TAtlasDocHistory.cMaxEntries, mHistory.Count);
    mSteps := 0;
    while mHistory.GoBack(mAddress) do
    begin
      Inc(mSteps);
    end;
    Assert.AreEqual(TAtlasDocHistory.cMaxEntries - 1, mSteps);
    Assert.AreEqual('P6', mHistory.Current.Path, 'die ältesten fallen weg');
  finally
    mHistory.Free;
  end;
end;

procedure TAtlasDocHistoryTests.AddressParentAndKey;
begin
  Assert.AreEqual('TBasis', Address('Basis', 'TBasis.Lade').Parent.Path);
  Assert.AreEqual('', Address('Basis', 'TBasis').Parent.Path);
  Assert.AreEqual('Basis', Address('Basis', 'TBasis').Parent.UnitName);
  Assert.IsTrue(Address('Basis', '').Parent.IsEmpty, 'über der Unit nichts');
  Assert.AreEqual('basis|tbasis', Address('Basis', 'TBasis').Key);
end;

{ TAtlasDocOutlineTests }

procedure TAtlasDocOutlineTests.Setup;
var
  mTree: TAtlasDocTreeInfo;
begin
  FOutline := TAtlasDocOutline.Create;
  mTree := Default(TAtlasDocTreeInfo);
  mTree.Total := 12;
  mTree.Documented := 9;
  mTree.Percent := 75;
  mTree.Units := [UnitEntry('Basis', 4, 2), UnitEntry('Fertig', 8, 8)];
  FOutline.SetTree(mTree);
end;

procedure TAtlasDocOutlineTests.TearDown;
begin
  FreeAndNil(FOutline);
end;

procedure TAtlasDocOutlineTests.UnitsAndStatus;
var
  mNodes: TArray<TAtlasDocNode>;
begin
  mNodes := FOutline.Units;
  Assert.AreEqual(Integer(2), Integer(Length(mNodes)));
  Assert.AreEqual(Double(50), mNodes[0].Percent, 0.001);
  Assert.IsFalse(mNodes[0].Documented);
  Assert.IsTrue(mNodes[1].Documented);
  Assert.AreEqual(2, FOutline.Status.Units);
  Assert.AreEqual(Integer(2), Integer(Length(FOutline.Layout.Roots)), 'ohne Projekte flach');
  Assert.AreEqual(Integer(0), Integer(Length(FOutline.Layout.Branches)));
  Assert.AreEqual(12, FOutline.Status.Declarations);
end;

procedure TAtlasDocOutlineTests.ChildrenNeedPage;
var
  mNodes: TArray<TAtlasDocNode>;
begin
  Assert.AreEqual(Integer(0), Integer(Length(FOutline.Children(Address('Basis', '')))), 'ohne Seite');
  FOutline.AddPage(UnitPage);
  mNodes := FOutline.Children(Address('Basis', ''));
  Assert.AreEqual(Integer(3), Integer(Length(mNodes)));
  Assert.AreEqual('TBasis', mNodes[0].Address.Path);
  Assert.IsTrue(mNodes[0].Expandable, 'Klasse');
  Assert.IsFalse(mNodes[1].Expandable, 'Aufzählung');
  Assert.AreEqual('Hilfe', mNodes[2].Address.Path);
  FOutline.AddPage(TypePage);
  mNodes := FOutline.Children(Address('Basis', 'TBasis'));
  Assert.AreEqual('TBasis.Lade', mNodes[0].Address.Path);
  Assert.AreEqual(9, mNodes[0].Line);
end;

procedure TAtlasDocOutlineTests.VisibilityFiltersMembers;
begin
  FOutline.AddPage(TypePage);
  Assert.AreEqual(Integer(2), Integer(Length(FOutline.Children(Address('Basis', 'TBasis')))), 'public');
  FOutline.Visibility := TAtlasDocOutline.cVisibilityProtected;
  Assert.AreEqual(Integer(3), Integer(Length(FOutline.Children(Address('Basis', 'TBasis')))), 'protected');
  FOutline.Visibility := TAtlasDocOutline.cVisibilityAll;
  Assert.AreEqual(Integer(4), Integer(Length(FOutline.Children(Address('Basis', 'TBasis')))), 'alle');
  FOutline.Visibility := TAtlasDocOutline.cVisibilityPublished;
  Assert.AreEqual(Integer(0), Integer(Length(FOutline.Children(Address('Basis', 'TBasis')))), 'published');
end;

procedure TAtlasDocOutlineTests.OnlyUndocumented;
var
  mNodes: TArray<TAtlasDocNode>;
begin
  FOutline.OnlyUndocumented := True;
  mNodes := FOutline.Units;
  Assert.AreEqual(Integer(1), Integer(Length(mNodes)), 'Fertig ist voll dokumentiert');
  FOutline.AddPage(UnitPage);
  mNodes := FOutline.Children(Address('Basis', ''));
  // TBasis ist dokumentiert, die Seite fehlt: bleibt, bis bekannt ist, ob Mitglieder fehlen.
  Assert.AreEqual(Integer(2), Integer(Length(mNodes)));
  Assert.AreEqual('TFarbe', mNodes[1].Name);
  FOutline.AddPage(TypePage);
  mNodes := FOutline.Children(Address('Basis', 'TBasis'));
  Assert.AreEqual(Integer(1), Integer(Length(mNodes)));
  Assert.AreEqual('Leer', mNodes[0].Name);
  Assert.AreEqual(Integer(2), Integer(Length(FOutline.Children(Address('Basis', '')))), 'TBasis hat Lücken');
end;

procedure TAtlasDocOutlineTests.GroupsByProject;
var
  mTree: TAtlasDocTreeInfo;
  mGroups: TArray<TAtlasDocGroup>;
begin
  mTree := FOutline.Tree;
  mTree.Projects := [ProjectEntry('App', TArray<string>.Create('Basis'), 50)];
  FOutline.SetTree(mTree);
  Assert.IsFalse(FOutline.Grouped, 'ein Projekt bleibt flach');
  mTree.Projects := [ProjectEntry('App', TArray<string>.Create('Basis', 'Fertig'), 75),
    ProjectEntry('Tests', TArray<string>.Create('Fertig', 'Fehlt'), 100)];
  FOutline.SetTree(mTree);
  Assert.IsTrue(FOutline.Grouped);
  mGroups := FOutline.Groups;
  Assert.AreEqual(Integer(2), Integer(Length(mGroups)));
  Assert.AreEqual('App', mGroups[0].Node.Name);
  Assert.AreEqual('project', mGroups[0].Node.Kind);
  Assert.IsTrue(mGroups[0].Node.Address.IsEmpty, 'Projekt hat keine Seite');
  Assert.AreEqual(Integer(2), Integer(Length(mGroups[0].Units)));
  Assert.AreEqual('Fertig', mGroups[1].Units[0].Name, 'gemeinsame Unit auch unter Tests');
  Assert.AreEqual(Integer(1), Integer(Length(mGroups[1].Units)), 'Fehlt steht nicht im Baum');
  Assert.AreEqual(Integer(2), Integer(Length(FOutline.Layout.Roots)), 'Baum des Fensters: Projekte oben');
  Assert.AreEqual(Integer(2), Integer(Length(FOutline.Layout.Branches)), 'Units je Projekt fest');
  Assert.AreEqual('Basis', FOutline.Layout.Branches[0].Children[0].Name);
  FOutline.OnlyUndocumented := True;
  mGroups := FOutline.Groups;
  Assert.AreEqual(Integer(1), Integer(Length(mGroups)), 'Tests hat nur Dokumentiertes');
  Assert.AreEqual('Basis', mGroups[0].Units[0].Name);
end;

procedure TAtlasDocOutlineTests.PathFromUnit;
var
  mPath: TArray<TAtlasDocAddress>;
begin
  mPath := FOutline.PathTo(Address('Basis', 'TBasis.Lade'));
  Assert.AreEqual(Integer(3), Integer(Length(mPath)));
  Assert.AreEqual('', mPath[0].Path);
  Assert.AreEqual('TBasis', mPath[1].Path);
  Assert.AreEqual('TBasis.Lade', mPath[2].Path);
  Assert.AreEqual(Integer(2), Integer(Length(FOutline.PathTo(Address('Basis', 'Hilfe')))));
end;

procedure TAtlasDocOutlineTests.ResolvesLinks;
begin
  Assert.AreEqual('TBasis.Lade', FOutline.ResolveLink('TBasis.Lade', 'Basis').Path, 'eigener Verweis');
  Assert.AreEqual('', FOutline.ResolveLink('Fertig', '').Path, 'Unit');
  Assert.AreEqual('Fertig', FOutline.ResolveLink('Fertig', '').UnitName);
  Assert.IsTrue(FOutline.ResolveLink('TBasis', '').IsEmpty, 'Seite der Unit fehlt');
  FOutline.AddPage(UnitPage);
  Assert.AreEqual('Basis', FOutline.ResolveLink('tbasis', '').UnitName, 'Typ einer geladenen Unit');
  Assert.IsTrue(FOutline.KnowsUnit('Basis'));
  Assert.IsFalse(FOutline.KnowsUnit('System.SysUtils'));
end;

procedure TAtlasDocOutlineTests.FindsNodeForSource;
var
  mNode: TAtlasDocNode;
begin
  FOutline.AddPage(TypePage);
  FOutline.OnlyUndocumented := True;
  Assert.IsTrue(FOutline.TryNode(Address('Basis', 'TBasis.Lade'), mNode), 'auch gefiltert');
  Assert.AreEqual('Basis.pas', mNode.FileName);
  Assert.AreEqual(9, mNode.Line);
  Assert.IsTrue(FOutline.OnlyUndocumented, 'Filter bleibt');
  Assert.IsTrue(FOutline.TryNode(Address('Fertig', ''), mNode));
  Assert.IsFalse(FOutline.TryNode(Address('Basis', 'TBasis.Fehlt'), mNode));
end;

function FileEntry(const AName, AFileName: string; ATotal, ADocumented: Integer): TAtlasDocUnitEntry;
begin
  Result := UnitEntry(AName, ATotal, ADocumented);
  Result.FileName := AFileName;
end;

/// <summary>Kinder des Zweigs mit der Adresse AAddress in ALayout; nil ohne.</summary>
function BranchOf(const ALayout: TAtlasDocLayout; const AAddress: TAtlasDocAddress): TArray<TAtlasDocNode>;
var
  mBranch: TAtlasDocBranch;
begin
  Result := nil;
  for mBranch in ALayout.Branches do
  begin
    if mBranch.Node.Address.SameAs(AAddress) then
    begin
      Exit(mBranch.Children);
    end;
  end;
end;

/// <summary>Projekte App (Debug, Shell) und Tests (Debug) mit Units in Ordnern, eine ohne Datei.</summary>
function FolderTree: TAtlasDocTreeInfo;
begin
  Result := Default(TAtlasDocTreeInfo);
  Result.Units := [FileEntry('App.Debug.Composition', 'Src\Debug\App.Debug.Composition.pas', 4, 2),
    FileEntry('App.Debug.Profiler', 'Src/Debug/App.Debug.Profiler.pas', 4, 4),
    FileEntry('App.Shell.Module', 'Src/Shell/App.Shell.Module.pas', 2, 2),
    FileEntry('App.Generated', '', 2, 1)];
end;

procedure TAtlasDocOutlineTests.FoldersByPath;
var
  mLayout: TAtlasDocLayout;
  mDebug: TArray<TAtlasDocNode>;
begin
  FOutline.SetTree(FolderTree);
  FOutline.ByFolder := True;
  mLayout := FOutline.Layout;
  Assert.AreEqual(Integer(3), Integer(Length(mLayout.Roots)), 'Debug, Shell, (ohne Ordner)');
  Assert.AreEqual('Debug', mLayout.Roots[0].Name);
  Assert.AreEqual('folder', mLayout.Roots[0].Kind);
  Assert.IsTrue(mLayout.Roots[0].Address.IsEmpty, 'Ordner hat keine Seite');
  Assert.IsTrue(mLayout.Roots[0].Expandable);
  Assert.AreEqual(Double(75), mLayout.Roots[0].Percent, 0.001, '6 von 8');
  Assert.IsFalse(mLayout.Roots[0].Documented);
  Assert.IsTrue(mLayout.Roots[1].Documented, 'Shell vollständig');
  Assert.AreEqual(TAtlasDocBrowserStrings.Text(TAtlasDocBrowserTextId.NoFolder), mLayout.Roots[2].Name);
  mDebug := BranchOf(mLayout, mLayout.Roots[0].Address);
  Assert.AreEqual(Integer(2), Integer(Length(mDebug)));
  Assert.AreEqual('App.Debug.Composition', mDebug[0].Name, 'voller Name für Tooltip');
  Assert.AreEqual('…Composition', mDebug[0].ShortName);
  Assert.AreEqual('App.Debug.Composition', mDebug[0].Address.UnitName, 'Unit wie in der flachen Ansicht');
  Assert.AreEqual(Double(50), mDebug[0].Percent, 0.001);
  Assert.AreEqual('App.Generated', BranchOf(mLayout, mLayout.Roots[2].Address)[0].Name);
  FOutline.OnlyUndocumented := True;
  mLayout := FOutline.FolderLayout;
  Assert.AreEqual(Integer(2), Integer(Length(mLayout.Roots)), 'Shell entfällt');
  Assert.AreEqual(Integer(1), Integer(Length(BranchOf(mLayout, mLayout.Roots[0].Address))), 'nur Composition');
end;

procedure TAtlasDocOutlineTests.FoldersUnderProjects;
var
  mTree: TAtlasDocTreeInfo;
  mLayout: TAtlasDocLayout;
  mApp, mTests: TArray<TAtlasDocNode>;
begin
  mTree := FolderTree;
  mTree.Projects := [ProjectEntry('App', TArray<string>.Create('App.Debug.Composition', 'App.Shell.Module'), 50),
    ProjectEntry('Tests', TArray<string>.Create('App.Debug.Profiler', 'App.Shell.Module'), 100)];
  FOutline.SetTree(mTree);
  mLayout := FOutline.FolderLayout;
  Assert.AreEqual(Integer(2), Integer(Length(mLayout.Roots)));
  Assert.AreEqual('project', mLayout.Roots[0].Kind);
  mApp := BranchOf(mLayout, mLayout.Roots[0].Address);
  mTests := BranchOf(mLayout, mLayout.Roots[1].Address);
  Assert.AreEqual(Integer(2), Integer(Length(mApp)), 'Debug und Shell unter App');
  Assert.AreEqual('Debug', mApp[0].Name);
  Assert.AreEqual('Debug', mTests[0].Name);
  Assert.IsFalse(mApp[0].Address.SameAs(mTests[0].Address), 'Ordner je Projekt eigen');
  Assert.AreEqual(Double(50), mApp[0].Percent, 0.001, 'nur Units des Projekts');
  Assert.AreEqual(Double(100), mTests[0].Percent, 0.001);
  Assert.AreEqual('App.Debug.Composition', BranchOf(mLayout, mApp[0].Address)[0].Name);
  FOutline.OnlyUndocumented := True;
  mLayout := FOutline.FolderLayout;
  Assert.AreEqual(Integer(1), Integer(Length(mLayout.Roots)), 'Tests ist vollständig');
  Assert.AreEqual(Integer(1), Integer(Length(BranchOf(mLayout, mLayout.Roots[0].Address))), 'nur Debug');
end;

{ TAtlasDocSheetTests }

function RefsOf(const ADoc: TAtlasDoc): TArray<TAtlasDocRun>;
var
  mSection: TAtlasDocSection;
  mRun: TAtlasDocRun;
  mList: TList<TAtlasDocRun>;
begin
  mList := TList<TAtlasDocRun>.Create;
  try
    for mSection in ADoc.Sections do
    begin
      for mRun in mSection.Runs do
      begin
        if mRun.Kind = TAtlasDocRunKind.Ref then
        begin
          mList.Add(mRun);
        end;
      end;
    end;
    Result := mList.ToArray;
  finally
    mList.Free;
  end;
end;

procedure TAtlasDocSheetTests.SignatureAndSummaryFirst;
var
  mPage: TAtlasDocPage;
  mDoc: TAtlasDoc;
begin
  mPage := TypePage;
  mPage.Doc := TAtlasDoc.FromText('Basis aller Quellen.');
  mDoc := TAtlasDocSheet.Compose(mPage);
  Assert.AreEqual(Ord(TAtlasDocSectionKind.Summary), Ord(mDoc.Sections[0].Kind));
  Assert.AreEqual(Ord(TAtlasDocRunKind.CodeBlock), Ord(mDoc.Sections[0].Runs[0].Kind));
  Assert.AreEqual('TBasis = class', mDoc.Sections[0].Runs[0].Text);
  Assert.Contains(mDoc.Sections[0].Text, 'Basis aller Quellen.');
  Assert.AreEqual(Integer(1), Integer(Length(mDoc.SectionsOf(TAtlasDocSectionKind.Summary))), 'eine Beschreibung');
end;

procedure TAtlasDocSheetTests.MembersAreReferences;
var
  mRefs: TArray<TAtlasDocRun>;
begin
  mRefs := RefsOf(TAtlasDocSheet.Compose(TypePage));
  Assert.AreEqual(Integer(4), Integer(Length(mRefs)));
  Assert.AreEqual('Lade', mRefs[0].Text);
  Assert.AreEqual('TBasis.Lade', mRefs[0].Location.Name);
  Assert.AreEqual('Basis', mRefs[0].Location.UnitName);
  Assert.AreEqual(8, mRefs[0].Location.Line, '0-basiert');
  Assert.IsTrue(mRefs[0].Location.HasLocation, 'anklickbar');
  mRefs := RefsOf(TAtlasDocSheet.Compose(UnitPage));
  Assert.AreEqual('TBasis', mRefs[0].Location.Name);
  Assert.AreEqual('Hilfe', mRefs[2].Location.Name);
end;

procedure TAtlasDocSheetTests.UndocumentedAndInherited;
var
  mPage: TAtlasDocPage;
  mDoc: TAtlasDoc;
begin
  mPage := TypePage;
  mPage.Members := nil;
  mPage.InheritedFrom := 'TUr.Lade';
  mDoc := TAtlasDocSheet.Compose(mPage);
  Assert.AreEqual(Integer(1), Integer(Length(mDoc.Sections)));
  Assert.IsTrue(mDoc.Sections[0].Runs[1].Italic, 'nicht dokumentiert');
  Assert.Contains(mDoc.Sections[0].Text, 'TUr.Lade');
  Assert.IsFalse(TAtlasDocSheet.Signature(UnitPage).Known, 'Unit ohne Signatur');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDocHistoryTests);
  TDUnitX.RegisterTestFixture(TAtlasDocOutlineTests);
  TDUnitX.RegisterTestFixture(TAtlasDocSheetTests);

end.
