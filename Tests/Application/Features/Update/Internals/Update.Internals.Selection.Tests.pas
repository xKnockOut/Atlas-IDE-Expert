unit Update.Internals.Selection.Tests;

// Tests des Update-Installers (#1519): Auswahl der Packages.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TUpdateInternalsSelectionTests = class
  public
    [Test]
    procedure ProposesSelection;
    [Test]
    procedure ResolvesSelection;
    [Test]
    procedure RemembersDeclined;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.UpdateRun,
  Atlas.Common.Updates.Contract,
  Update.Internals.Selection;

{ TUpdateInternalsSelectionTests }

function Input(ANewModules: TUpdateNewModules): TUpdateSelectionInput;
begin
  Result := Default(TUpdateSelectionInput);
  Result.Staged := TArray<string>.Create('Atlas.IDE.Base', 'Atlas.IDE.Debugger', 'Atlas.IDE.Search',
    'Atlas.IDE.Tracker', 'Atlas.IDE.Welcome');
  Result.Registered := TArray<string>.Create('Atlas.IDE.Base', 'Atlas.IDE.Debugger');
  // Tracker liegt im Ordner, ist aber nicht eingetragen (früher abgewählt).
  Result.Present := TArray<string>.Create('Atlas.IDE.Base', 'Atlas.IDE.Debugger', 'Atlas.IDE.Tracker');
  Result.Declined := TArray<string>.Create('Atlas.IDE.Welcome');
  Result.NewModules := ANewModules;
end;

procedure TUpdateInternalsSelectionTests.ProposesSelection;
var
  mCandidates: TArray<TUpdateCandidate>;
begin
  mCandidates := TUpdateSelection.Candidates(Input(TUpdateNewModules.Ask));
  Assert.IsTrue(mCandidates[0].Required and mCandidates[0].Selected);
  Assert.IsTrue(mCandidates[1].Installed and mCandidates[1].Selected);
  Assert.IsTrue(mCandidates[2].IsNew and mCandidates[2].Selected);
  Assert.IsFalse(mCandidates[3].IsNew or mCandidates[3].Selected);
  Assert.IsTrue(mCandidates[4].Declined and not mCandidates[4].Selected);
  Assert.IsTrue(TUpdateSelection.MustAsk(mCandidates, TUpdateNewModules.Ask));
  mCandidates := TUpdateSelection.Candidates(Input(TUpdateNewModules.Skip));
  Assert.IsFalse(mCandidates[2].Selected);
  Assert.IsFalse(TUpdateSelection.MustAsk(mCandidates, TUpdateNewModules.Skip));
end;

procedure TUpdateInternalsSelectionTests.ResolvesSelection;
var
  mCandidates: TArray<TUpdateCandidate>;
  mSelected: TArray<string>;
begin
  mCandidates := TUpdateSelection.Candidates(Input(TUpdateNewModules.Install));
  mSelected := TUpdateSelection.Resolve(mCandidates, nil);
  Assert.AreEqual('Atlas.IDE.Base,Atlas.IDE.Debugger,Atlas.IDE.Search', string.Join(',', mSelected));
  // Der Kern bleibt, auch wenn er fehlt.
  mSelected := TUpdateSelection.Resolve(mCandidates, TArray<string>.Create('Atlas.IDE.Tracker'));
  Assert.AreEqual('Atlas.IDE.Base,Atlas.IDE.Tracker', string.Join(',', mSelected));
  Assert.WillRaise(
    procedure
    begin
      TUpdateSelection.Resolve(mCandidates, TArray<string>.Create('Atlas.IDE.Unbekannt'));
    end, EUpdateError);
end;

procedure TUpdateInternalsSelectionTests.RemembersDeclined;
var
  mCandidates: TArray<TUpdateCandidate>;
  mDeclined: TArray<string>;
begin
  mCandidates := TUpdateSelection.Candidates(Input(TUpdateNewModules.Ask));
  mDeclined := TUpdateSelection.Declined(TArray<string>.Create('Atlas.IDE.Welcome', 'Atlas.IDE.Alt'), mCandidates,
    TArray<string>.Create('Atlas.IDE.Base', 'Atlas.IDE.Welcome'));
  Assert.AreEqual('Atlas.IDE.Alt,Atlas.IDE.Search', string.Join(',', mDeclined));
  Assert.AreEqual('a,b', string.Join(',', TUpdateSelection.ParseLines(' a '#13#10#13#10'b')));
  Assert.AreEqual('a'#13#10'b'#13#10, TUpdateSelection.JoinLines(TArray<string>.Create('a', 'b')));
end;

initialization
  TDUnitX.RegisterTestFixture(TUpdateInternalsSelectionTests);

end.
