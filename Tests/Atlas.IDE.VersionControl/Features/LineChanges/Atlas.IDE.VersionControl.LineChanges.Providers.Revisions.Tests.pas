/// <summary>Tests für die Revision einer Vergleichsbasis, wie die Shell sie über IAtlasLineRevisions fragt
/// (#898).</summary>
unit Atlas.IDE.VersionControl.LineChanges.Providers.Revisions.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>TAtlasLineRevisions über IAtlasLineRevisions.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasLineRevisionsTests = class
  public
    /// <summary>Ein Stand der Basis wird mit seiner kurzen Revision genannt.</summary>
    [Test]
    procedure NamesTheRevisionOfTheBase;
    /// <summary>Ohne wählbare Basis ist keine Revision bekannt.</summary>
    [Test]
    procedure WithoutComparisonNothingIsKnown;
  end;

implementation

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.Comparison,
  Atlas.VersionControl.Repository.Null,
  Atlas.IDE.VersionControl.LineChanges.Contract.Comparison,
  Atlas.IDE.VersionControl.LineChanges.Providers.Revisions;

type
  /// <summary>Git mit einem festen Stand der Basis.</summary>
  TFixedStandVcs = class(TAtlasNullVersionControl, IAtlasVersionControl, IAtlasVcsComparison)
  public
    /// <summary>Immer Git.</summary>
    function Kind: TAtlasVcsKind;
    /// <summary>Löst jede Basis zum selben Commit auf.</summary>
    function ResolveBase(const ABase: TAtlasVcsBase; const AMainBranch: string;
      out AStand: TAtlasVcsBaseStand): TAtlasVcsOutcome;
    /// <summary>Kein Inhalt.</summary>
    function ContentAt(const AFileName: string; const AStand: TAtlasVcsBaseStand; out AContent: TBytes;
      out AFound: Boolean): TAtlasVcsOutcome;
  end;

{ TFixedStandVcs }

function TFixedStandVcs.Kind: TAtlasVcsKind;
begin
  Result := TAtlasVcsKind.Git;
end;

function TFixedStandVcs.ResolveBase(const ABase: TAtlasVcsBase; const AMainBranch: string;
  out AStand: TAtlasVcsBaseStand): TAtlasVcsOutcome;
begin
  AStand := Default(TAtlasVcsBaseStand);
  AStand.Revision := '0123456789abcdef';
  Result := TAtlasVcsOutcome.Ok;
end;

function TFixedStandVcs.ContentAt(const AFileName: string; const AStand: TAtlasVcsBaseStand; out AContent: TBytes;
  out AFound: Boolean): TAtlasVcsOutcome;
begin
  AContent := nil;
  AFound := False;
  Result := TAtlasVcsOutcome.Failed;
end;

{ TAtlasLineRevisionsTests }

procedure TAtlasLineRevisionsTests.NamesTheRevisionOfTheBase;
var
  mRevisions: IAtlasLineRevisions;
  mVcs: IAtlasVersionControl;
begin
  mRevisions := TAtlasLineRevisions.Create;
  mVcs := TFixedStandVcs.Create(TAtlasVcsOutcome.NoWorkingCopy);
  Assert.AreEqual('0123456',
    mRevisions.RevisionOf(mVcs, TAtlasVcsBase.FromText('revision:0123456789abcdef'), 'develop'));
end;

procedure TAtlasLineRevisionsTests.WithoutComparisonNothingIsKnown;
var
  mRevisions: IAtlasLineRevisions;
  mVcs: IAtlasVersionControl;
begin
  mRevisions := TAtlasLineRevisions.Create;
  mVcs := TAtlasNullVersionControl.Create(TAtlasVcsOutcome.NoWorkingCopy);
  Assert.AreEqual('', mRevisions.RevisionOf(mVcs, TAtlasVcsBase.FromText('upstream'), 'develop'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLineRevisionsTests);

end.
