unit Atlas.VersionControl.Repository.Contract.Comparison.Tests;

// Vergleichsbasis als Text der Einstellung editor.gitGutter.base (#898): lesen, schreiben und die Vorgabe bei
// Unbekanntem.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasVcsBaseTests = class
  public
    /// <summary>Jede Art hin und zurück; Branch und Revision mit Namen.</summary>
    [Test]
    procedure TextRoundTrips;
    /// <summary>Groß-/Kleinschreibung des Schlüsselworts und Leerraum egal, der Name bleibt wie geschrieben.</summary>
    [Test]
    procedure ReadsKeywordsWithoutCase;
    /// <summary>Leer, unbekannt oder ohne nötigen Namen: letzter Stand der Arbeitskopie.</summary>
    [Test]
    procedure FallsBackToWorkingCopy;
  end;

implementation

uses
  Atlas.VersionControl.Repository.Contract.Comparison;

procedure AssertBase(const AText: string; AKind: TAtlasVcsBaseKind; const AName: string);
var
  mBase: TAtlasVcsBase;
begin
  mBase := TAtlasVcsBase.FromText(AText);
  Assert.AreEqual<TAtlasVcsBaseKind>(AKind, mBase.Kind, AText);
  Assert.AreEqual(AName, mBase.Name, AText);
end;

{ TAtlasVcsBaseTests }

procedure TAtlasVcsBaseTests.TextRoundTrips;
begin
  Assert.AreEqual('workingCopy', TAtlasVcsBase.Make(TAtlasVcsBaseKind.WorkingCopy, '').ToText);
  Assert.AreEqual('upstream', TAtlasVcsBase.Make(TAtlasVcsBaseKind.Upstream, '').ToText);
  Assert.AreEqual('branchPoint', TAtlasVcsBase.Make(TAtlasVcsBaseKind.BranchPoint, '').ToText);
  Assert.AreEqual('branch:origin/feature/x', TAtlasVcsBase.Make(TAtlasVcsBaseKind.Branch, 'origin/feature/x').ToText);
  Assert.AreEqual('revision:r42', TAtlasVcsBase.Make(TAtlasVcsBaseKind.Revision, 'r42').ToText);
  AssertBase('workingCopy', TAtlasVcsBaseKind.WorkingCopy, '');
  AssertBase('upstream', TAtlasVcsBaseKind.Upstream, '');
  AssertBase('branchPoint', TAtlasVcsBaseKind.BranchPoint, '');
  AssertBase('branch:origin/feature/x', TAtlasVcsBaseKind.Branch, 'origin/feature/x');
  AssertBase('revision:r42', TAtlasVcsBaseKind.Revision, 'r42');
end;

procedure TAtlasVcsBaseTests.ReadsKeywordsWithoutCase;
begin
  AssertBase(' UPSTREAM ', TAtlasVcsBaseKind.Upstream, '');
  AssertBase('branchpoint', TAtlasVcsBaseKind.BranchPoint, '');
  AssertBase('Branch: Feature/X ', TAtlasVcsBaseKind.Branch, 'Feature/X');
end;

procedure TAtlasVcsBaseTests.FallsBackToWorkingCopy;
begin
  AssertBase('', TAtlasVcsBaseKind.WorkingCopy, '');
  AssertBase('main', TAtlasVcsBaseKind.WorkingCopy, '');
  AssertBase('branch:', TAtlasVcsBaseKind.WorkingCopy, '');
  AssertBase('revision: ', TAtlasVcsBaseKind.WorkingCopy, '');
  Assert.AreEqual<TAtlasVcsBaseKind>(TAtlasVcsBaseKind.WorkingCopy,
    TAtlasVcsBase.Make(TAtlasVcsBaseKind.Branch, ' ').Kind, 'Branch ohne Namen');
  Assert.AreEqual('', TAtlasVcsBase.Make(TAtlasVcsBaseKind.Upstream, 'x').Name, 'Name nur, wo er zählt');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasVcsBaseTests);

end.
