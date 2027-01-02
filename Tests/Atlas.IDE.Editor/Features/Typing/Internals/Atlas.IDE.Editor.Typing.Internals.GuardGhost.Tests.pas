unit Atlas.IDE.Editor.Typing.Internals.GuardGhost.Tests;

// Freigabe absichern als Schattentext (#3254): Vorprüfung nach Enter und Vorschlag aus der Antwort der
// Vervollständigung. Ohne Editor und Server, läuft auch unter FPC.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasGuardGhostTests = class
  public
    /// <summary>Nur leere Zeile nach "… := ….Create…;" fragt den Server.</summary>
    [Test]
    procedure CandidateAfterCreate;
    /// <summary>try…finally mit Schreibmarke in der Zeile im try.</summary>
    [Test]
    procedure ProposalFromGuardItem;
    /// <summary>Result: try…except mit Result.Free und raise.</summary>
    [Test]
    procedure ProposalForResult;
    /// <summary>Ohne Absicherung oder mit anderem Eintrag kein Vorschlag.</summary>
    [Test]
    procedure NoProposalWithoutGuard;
    /// <summary>Eine Antwort, deren items keine Liste ist, gibt keinen Vorschlag statt einer Ausnahme
    /// (#4611).</summary>
    [Test]
    procedure ItemsOfOtherKindAreIgnored;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Base.Foundation.GhostSuggestions,
  Atlas.IDE.Editor.Typing.Internals.GuardGhost;

/// <summary>Antwort mit einem Eintrag; AGuard leer = ohne data.guard.</summary>
function Response(const AGuard, ANewText: string): TJSONValue;
var
  mItem, mData: TJSONObject;
begin
  mItem := TJSONObject.Create;
  mItem.AddPair('label', 'Protect with try…finally');
  mItem.AddPair('detail', 'L.Free');
  if AGuard <> '' then
  begin
    mData := TJSONObject.Create;
    mData.AddPair('guard', AGuard);
    mItem.AddPair('data', mData);
  end;
  mItem.AddPair('textEdit', TJSONObject.Create.AddPair('newText', ANewText));
  Result := TJSONObject.Create.AddPair('items', TJSONArray.Create.Add(mItem));
end;

function Proposal(AResponse: TJSONValue; ALine: Integer; out AProposal: TAtlasGhostProposal): Boolean;
begin
  try
    Result := TAtlasGuardGhost.ProposalOf(AResponse, ALine, AProposal);
  finally
    AResponse.Free;
  end;
end;

{ TAtlasGuardGhostTests }

procedure TAtlasGuardGhostTests.CandidateAfterCreate;
const
  cHead = 'procedure A;'#13#10'begin'#13#10;
begin
  Assert.IsTrue(TAtlasGuardGhost.Candidate(cHead + '  L := TStringList.Create;'#13#10'  '#13#10'end;', 3));
  Assert.IsTrue(TAtlasGuardGhost.Candidate(cHead + '  S := TFileStream.Create(N, fmCreate); // neu'#13#10, 3));
  Assert.IsTrue(TAtlasGuardGhost.Candidate(cHead + '  Result := TList.create;'#13#10'', 3));
  // Zeile nicht leer, kein Create, kein ";", Zeile 0.
  Assert.IsFalse(TAtlasGuardGhost.Candidate(cHead + '  L := TStringList.Create;'#13#10'  L.Add'#13#10, 3));
  Assert.IsFalse(TAtlasGuardGhost.Candidate(cHead + '  L := Liste;'#13#10#13#10, 3));
  Assert.IsFalse(TAtlasGuardGhost.Candidate(cHead + '  L := TStringList.Create'#13#10#13#10, 3));
  Assert.IsFalse(TAtlasGuardGhost.Candidate('', 0));
  Assert.IsFalse(TAtlasGuardGhost.Candidate(cHead, 9));
end;

procedure TAtlasGuardGhostTests.ProposalFromGuardItem;
var
  mProposal: TAtlasGhostProposal;
begin
  Assert.IsTrue(Proposal(Response('newLine', #13#10'  try'#13#10'    $0'#13#10'  finally'#13#10'    L.Free;' +
    #13#10'  end;'), 4, mProposal));
  Assert.AreEqual('  try|    |  finally|    L.Free;|  end;', string.Join('|', mProposal.Lines));
  Assert.AreEqual(5, mProposal.CursorLine);
  Assert.AreEqual(4, mProposal.CursorCharacter);
  Assert.AreEqual('Protect with try…finally', mProposal.StatusText);
  Assert.AreEqual('L.Free', mProposal.Hint);
end;

procedure TAtlasGuardGhostTests.ProposalForResult;
var
  mProposal: TAtlasGhostProposal;
begin
  Assert.IsTrue(Proposal(Response('newLine', #10'  try'#10'    $0'#10'  except'#10'    Result.Free;'#10'    raise;' +
    #10'  end;'), 2, mProposal));
  Assert.AreEqual('  try|    |  except|    Result.Free;|    raise;|  end;', string.Join('|', mProposal.Lines));
  Assert.AreEqual(3, mProposal.CursorLine);
end;

procedure TAtlasGuardGhostTests.NoProposalWithoutGuard;
var
  mProposal: TAtlasGhostProposal;
begin
  Assert.IsFalse(Proposal(Response('', #13#10'  try'), 1, mProposal));
  Assert.IsFalse(Proposal(Response('routineEnd', #13#10'  try'), 1, mProposal));
  // Mit fehlendem ";" beginnt die Änderung nicht mit einem Zeilenumbruch: kein Block für die leere Zeile.
  Assert.IsFalse(Proposal(Response('newLine', ';'#13#10'  try'), 1, mProposal));
  Assert.IsFalse(Proposal(TJSONArray.Create, 1, mProposal));
  Assert.IsFalse(TAtlasGuardGhost.ProposalOf(nil, 1, mProposal));
end;

procedure TAtlasGuardGhostTests.ItemsOfOtherKindAreIgnored;
var
  mProposal: TAtlasGhostProposal;
begin
  Assert.IsFalse(Proposal(TJSONObject.ParseJSONValue('{"items":{}}'), 1, mProposal));
  Assert.IsFalse(Proposal(TJSONObject.ParseJSONValue('{"items":null}'), 1, mProposal));
  Assert.IsFalse(Proposal(TJSONObject.Create, 1, mProposal));
end;

end.
