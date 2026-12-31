/// <summary>Befehl „Änderungsmarken vergleichen mit …“ (#898): sein Text mit der jetzigen Vergleichsbasis.</summary>
unit Atlas.IDE.VersionControl.LineChanges.Hosting.BaseCommand.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.VersionControl.LineChanges.Contract.Comparison;

type
  /// <summary>TAtlasIdeLineBase ohne IDE; die Vergleichsbasis ist eine Attrappe.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasIdeLineBaseTests = class
  private
    FSaved: TAtlasLanguage;
    FComparison: TObject;
    FComparisonRef: IAtlasLineComparison;
    /// <summary>Text zur Basis ABase (wie in der Einstellung) in einer Arbeitskopie der Art AKind.</summary>
    function TextFor(const ABase: string; AKind: TAtlasVcsKind): string;
    /// <summary>So oft wurde seit SetUp nach dem Hauptbranch gefragt.</summary>
    function Asked: Integer;
  public
    /// <summary>Attrappe anlegen, Texte auf Deutsch.</summary>
    [Setup]
    procedure SetUp;
    /// <summary>Dienste zurückgeben, Sprache wiederherstellen.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Den Hauptbranch zu bestimmen kostet Plattenzugriffe: nur, wenn der Text ihn nennt.</summary>
    [Test]
    procedure CurrentTextAsksForMainBranchOnlyAtBranchPoint;
    /// <summary>Ohne Dienste kein Text.</summary>
    [Test]
    procedure NoTextWithoutServices;
  end;

implementation

uses
  Atlas.VersionControl.Repository.Contract.Comparison,
  Atlas.IDE.VersionControl.LineChanges.Hosting.BaseCommand;

type
  /// <summary>Vergleichsbasis im Speicher, die Fragen nach dem Hauptbranch zählt.</summary>
  TCountingComparison = class(TInterfacedObject, IAtlasLineComparison)
  private
    FBase: TAtlasVcsBase;
    FAsked: Integer;
  public
    /// <inheritdoc/>
    function Current: TAtlasVcsBase;
    /// <inheritdoc/>
    procedure Choose(const ABase: TAtlasVcsBase);
    /// <inheritdoc/>
    function MainBranch: string;
    /// <inheritdoc/>
    function Read(const AVcs: IAtlasVersionControl; const AFileName: string; const ABase: TAtlasVcsBase;
      const AMainBranch: string): TAtlasLineStand;
  end;

{ TCountingComparison }

function TCountingComparison.Current: TAtlasVcsBase;
begin
  Result := FBase;
end;

procedure TCountingComparison.Choose(const ABase: TAtlasVcsBase);
begin
  FBase := ABase;
end;

function TCountingComparison.MainBranch: string;
begin
  Inc(FAsked);
  Result := 'develop';
end;

function TCountingComparison.Read(const AVcs: IAtlasVersionControl; const AFileName: string;
  const ABase: TAtlasVcsBase; const AMainBranch: string): TAtlasLineStand;
begin
  Result := Default(TAtlasLineStand);
end;

{ TAtlasIdeLineBaseTests }

procedure TAtlasIdeLineBaseTests.SetUp;
begin
  FSaved := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FComparison := TCountingComparison.Create;
  FComparisonRef := TCountingComparison(FComparison);
end;

procedure TAtlasIdeLineBaseTests.TearDown;
begin
  TAtlasIdeLineBase.Uninstall;
  FComparison := nil;
  FComparisonRef := nil;
  TAtlasStrings.Language := FSaved;
end;

function TAtlasIdeLineBaseTests.TextFor(const ABase: string; AKind: TAtlasVcsKind): string;
var
  mServices: TAtlasLineBaseServices;
begin
  mServices := Default(TAtlasLineBaseServices);
  mServices.Comparison := FComparisonRef;
  mServices.Kind :=
    function: TAtlasVcsKind
    begin
      Result := AKind;
    end;
  FComparisonRef.Choose(TAtlasVcsBase.FromText(ABase));
  TAtlasIdeLineBase.Install(mServices);
  Result := TAtlasIdeLineBase.CurrentText;
end;

function TAtlasIdeLineBaseTests.Asked: Integer;
begin
  Result := TCountingComparison(FComparison).FAsked;
end;

procedure TAtlasIdeLineBaseTests.CurrentTextAsksForMainBranchOnlyAtBranchPoint;
begin
  Assert.Contains(TextFor('workingCopy', TAtlasVcsKind.Git), 'HEAD');
  Assert.Contains(TextFor('branch:feature/a', TAtlasVcsKind.Git), 'feature/a');
  Assert.AreNotEqual('', TextFor('branchPoint', TAtlasVcsKind.Svn));
  Assert.AreEqual(0, Asked, 'der Text nennt ihn nicht');
  Assert.Contains(TextFor('branchPoint', TAtlasVcsKind.Git), 'develop');
  Assert.AreEqual(1, Asked);
end;

procedure TAtlasIdeLineBaseTests.NoTextWithoutServices;
begin
  TAtlasIdeLineBase.Uninstall;
  Assert.AreEqual('', TAtlasIdeLineBase.CurrentText);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeLineBaseTests);

end.
