unit Atlas.IDE.Editor.Shell.Texts.Tests;

// Texte des Features Editor: jede Id in beiden Sprachen, gleiche Platzhalter; ebenso die Tabellen der Editorteile
// (Atlas.IDE.Editor.<Feature>.Hosting.Texts, Refactoring.Texts), und jede folgt der Sprache von Base.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasEditorStringsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
    [Test]
    procedure FeatureTextsExistInBothLanguages;
    [Test]
    procedure FeatureTextsFollowLanguageOfBase;
    [Test]
    procedure RefactoringFmtInsertsArguments;
    /// <summary>Fmt der Tabellen der Editorteile setzt die Werte in den Text der aktuellen Sprache ein.</summary>
    [Test]
    procedure FeatureFmtInsertsValues;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Editor.Shell.Texts,
  Atlas.IDE.Editor.Completion.Hosting.SettingsTexts,
  Atlas.IDE.Editor.ExpressionType.Hosting.Texts,
  Atlas.IDE.Editor.LinkedEditing.Hosting.Texts,
  Atlas.IDE.Editor.MultiCursor.Hosting.Texts,
  Atlas.IDE.Editor.Refactoring.Internals.Texts,
  Atlas.IDE.Editor.Selection.Hosting.Texts,
  Atlas.IDE.Editor.Settings.Hosting.Texts,
  Atlas.IDE.Editor.Typing.Hosting.Texts,
  Atlas.IDE.Editor.Unwrap.Hosting.Texts;

/// <summary>Texttabellen der Editorteile.</summary>
function FeatureTables: TArray<TAtlasTextTable>;
begin
  SetLength(Result, 9);
  Result[0] := TextTable('ExpressionType', Ord(High(TAtlasExpressionTypeUiTextId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasExpressionTypeUiTexts.Text(TAtlasExpressionTypeUiTextId(AIndex));
    end);
  Result[1] := TextTable('LinkedEditing', Ord(High(TAtlasLinkedEditingUiTextId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasLinkedEditingUiTexts.Text(TAtlasLinkedEditingUiTextId(AIndex));
    end);
  Result[2] := TextTable('MultiCursor', Ord(High(TAtlasMultiCursorUiTextId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasMultiCursorUiTexts.Text(TAtlasMultiCursorUiTextId(AIndex));
    end);
  Result[3] := TextTable('Selection', Ord(High(TAtlasSelectionUiTextId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasSelectionUiTexts.Text(TAtlasSelectionUiTextId(AIndex));
    end);
  Result[4] := TextTable('Typing', Ord(High(TAtlasTypingUiTextId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasTypingUiTexts.Text(TAtlasTypingUiTextId(AIndex));
    end);
  Result[5] := TextTable('Unwrap', Ord(High(TAtlasUnwrapUiTextId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasUnwrapUiTexts.Text(TAtlasUnwrapUiTextId(AIndex));
    end);
  Result[6] := TextTable('Refactoring', Ord(High(TAtlasRefactoringTextId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId(AIndex));
    end);
  Result[7] := TextTable('CompletionPage', Ord(High(TAtlasCompletionPageTextId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasCompletionPageStrings.Text(TAtlasCompletionPageTextId(AIndex));
    end);
  Result[8] := TextTable('EditorPage', Ord(High(TAtlasEditorPageTextId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasEditorPageStrings.Text(TAtlasEditorPageTextId(AIndex));
    end);
end;

{ TAtlasEditorStringsTests }

procedure TAtlasEditorStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasEditorTextId;
  mGerman: string;
  mCount: Integer;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  mCount := 0;
  try
    for mId := Low(TAtlasEditorTextId) to High(TAtlasEditorTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasEditorStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasEditorStrings.Text(mId), Ord(mId));
      Inc(mCount);
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.AreEqual(Ord(High(TAtlasEditorTextId)) + 1, mCount, 'jede Id geprüft');
end;

procedure TAtlasEditorStringsTests.FollowsLanguageOfBase;
var
  mId: TAtlasEditorTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Features.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasEditorTextId) to High(TAtlasEditorTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasEditorStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasEditorStrings.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasEditorStringsTests.FeatureTextsExistInBothLanguages;
begin
  AssertTablesInBothLanguages(FeatureTables);
end;

procedure TAtlasEditorStringsTests.FeatureTextsFollowLanguageOfBase;
begin
  AssertTablesFollowLanguage(FeatureTables);
end;

procedure TAtlasEditorStringsTests.RefactoringFmtInsertsArguments;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.StartsWith('The method is bound to OnClick;',
      TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.SigEventFixed, ['OnClick']));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasEditorStringsTests.FeatureFmtInsertsValues;
begin
  AssertInBothLanguages('i: Byte wird zu Integer erweitert', 'i: Byte is widened to Integer',
    function: string
    begin
      Result := TAtlasExpressionTypeUiTexts.Fmt(TAtlasExpressionTypeUiTextId.ExpressionTypeWiden,
        ['i', 'Byte', 'Integer']);
    end);
  AssertInBothLanguages('3 Vorkommen', '3 occurrences',
    function: string
    begin
      Result := TAtlasLinkedEditingUiTexts.Fmt(TAtlasLinkedEditingUiTextId.LinkedEditingCount, [3]);
    end);
  AssertInBothLanguages('4 Einfügemarken', '4 cursors',
    function: string
    begin
      Result := TAtlasMultiCursorUiTexts.Fmt(TAtlasMultiCursorUiTextId.MultiCursorStatus, [4]);
    end);
  AssertInBothLanguages('7 Treffer', '7 matches',
    function: string
    begin
      Result := TAtlasSelectionUiTexts.Fmt(TAtlasSelectionUiTextId.SelectionMatchesCount, [7]);
    end);
  AssertInBothLanguages('Unit ergänzen: System.Math', 'Add unit: System.Math',
    function: string
    begin
      Result := TAtlasTypingUiTexts.Fmt(TAtlasTypingUiTextId.SmartPasteOne, ['System.Math']);
    end);
  AssertInBothLanguages('Umschließung entfernen fehlgeschlagen: Body',
    'Remove surrounding construct failed: Body',
    function: string
    begin
      Result := TAtlasUnwrapUiTexts.Fmt(TAtlasUnwrapUiTextId.UnwrapFailed, ['Body']);
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasEditorStringsTests);

end.
