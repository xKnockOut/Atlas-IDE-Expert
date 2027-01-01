/// <summary>Abwählbare Teile einer Code-Aktion (#2054).</summary>
unit Atlas.Plugin.Lsp.Contract.CodeActions.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>WithChoices behält nur Änderungen, deren Teile alle gewählt sind.</summary>
  [TestFixture]
  TLspCodeActionContractTests = class
  public
    /// <summary>Änderungen ohne Teil bleiben immer, sonst müssen alle Teile gewählt sein.</summary>
    [Test]
    procedure KeepsEditsOfChosenParts;
    /// <summary>Bei mehr als einer Datei bleibt die Aktion, wie sie ist.</summary>
    [Test]
    procedure SeveralFilesStayUnchanged;
  end;

implementation

uses
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Lsp.Contract.WorkspaceEdits,
  Atlas.Plugin.Lsp.Contract.CodeActions;

/// <summary>Aktion mit zwei Teilen und drei Änderungen (ohne Teil, Teil 0, beide Teile) in AFiles Dateien.</summary>
function Sample(AFiles: Integer): TLspCodeAction;
var
  mIndex: Integer;
begin
  Result := Default(TLspCodeAction);
  SetLength(Result.Choices, 2);
  SetLength(Result.Edit.Files, AFiles);
  SetLength(Result.Edit.Files[0].Edits, 3);
  for mIndex := 0 to 2 do
  begin
    Result.Edit.Files[0].Edits[mIndex].NewText := Chr(Ord('A') + mIndex);
  end;
  SetLength(Result.EditChoices, 3);
  Result.EditChoices[1] := TArray<Integer>.Create(0);
  Result.EditChoices[2] := TArray<Integer>.Create(0, 1);
end;

{ TLspCodeActionContractTests }

procedure TLspCodeActionContractTests.KeepsEditsOfChosenParts;
var
  mAction, mChosen: TLspCodeAction;
begin
  mAction := Sample(1);
  mChosen := mAction.WithChoices([True, False]);
  Assert.AreEqual(2, Integer(Length(mChosen.Edit.Files[0].Edits)));
  Assert.AreEqual('A', mChosen.Edit.Files[0].Edits[0].NewText);
  Assert.AreEqual('B', mChosen.Edit.Files[0].Edits[1].NewText);
  Assert.AreEqual(3, Integer(Length(mAction.Edit.Files[0].Edits)), 'Das Original bleibt vollständig');
end;

procedure TLspCodeActionContractTests.SeveralFilesStayUnchanged;
var
  mChosen: TLspCodeAction;
begin
  mChosen := Sample(2).WithChoices([False, False]);
  Assert.AreEqual(3, Integer(Length(mChosen.Edit.Files[0].Edits)));
end;

initialization
  TDUnitX.RegisterTestFixture(TLspCodeActionContractTests);

end.
