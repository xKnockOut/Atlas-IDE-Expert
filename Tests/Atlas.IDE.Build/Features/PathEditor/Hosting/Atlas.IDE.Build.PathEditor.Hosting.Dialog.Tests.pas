unit Atlas.IDE.Build.PathEditor.Hosting.Dialog.Tests;

// Dialog „Pfad bearbeiten“ (#781): entsteht mit einer Zeile je Eintrag der offenen Ebene und bekommt Fenster für sich
// und alle Steuerelemente (TAtlasDialogSmoke); Hinzufügen, Entfernen, Verschieben, Einfügen einer ;-Liste und Kopieren
// wirken auf die Liste des Editors, „In alle Konfigurationen übernehmen“ bringt den Eintrag in das Gegenstück, die
// Fußzeile fasst die Änderung zusammen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasPathEditorDialogTests = class
  public
    [Test]
    procedure BuildsWithWindowAndOneRowPerEntry;
    [Test]
    procedure SelectLevelShowsThatLevelsRows;
    [Test]
    procedure AddAppendsThePickedFolderBeforeTheInheritMarker;
    [Test]
    procedure RemoveTakesTheSelectedRow;
    [Test]
    procedure MoveDownSwapsWithTheNextRow;
    [Test]
    procedure PasteInsertsEveryItemOfTheClipboardList;
    [Test]
    procedure CopyHandsTheSelectedEntriesToTheClipboard;
    [Test]
    procedure ShareBringsTheEntryIntoTheOtherConfiguration;
    [Test]
    procedure ShareOnTheBaseLevelNamesMissingCounterparts;
    [Test]
    procedure FooterSummarizesTheChange;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Projects.PathMacros,
  Atlas.IDE.Build.Framework.Paths.Contract,
  Atlas.IDE.Build.Framework.Paths.List,
  Atlas.IDE.Build.PathEditor.Hosting.Editor,
  Atlas.IDE.Build.PathEditor.Contract,
  Atlas.IDE.Build.PathEditor.Hosting.Texts,
  Atlas.IDE.Build.PathEditor.Hosting.Dialog,
  Atlas.Tests.DialogSmoke;

const
  cProjectDir = 'C:\Proj\App';
  cOption = 'DCC_UnitSearchPath';
  cInherit = '$(DCC_UnitSearchPath)';

/// <summary>Hängt eine Ebene an die Quelle an.</summary>
procedure AddLevel(var ASource: TAtlasPathSource; const ACaption, AGroup: string; AIsBase: Boolean;
  const AEntries: TArray<string>);
var
  mLevel: TAtlasPathLevel;
begin
  mLevel := Default(TAtlasPathLevel);
  mLevel.Caption := ACaption;
  mLevel.Group := AGroup;
  mLevel.IsBase := AIsBase;
  mLevel.Entries := AEntries;
  ASource.Levels := ASource.Levels + TAtlasPathLevels.Create(mLevel);
end;

/// <summary>Basis, Debug und Release mit den Gegenstücken Debug und Release; Debug ist offen.</summary>
function SearchSource: TAtlasPathSource;
begin
  Result := Default(TAtlasPathSource);
  Result.Kind := TAtlasPathKind.Search;
  Result.Project := 'C:\Proj\App\App.dproj';
  Result.Folder := cProjectDir;
  Result.Option := cOption;
  AddLevel(Result, 'Base', '', True, TArray<string>.Create('..\Common'));
  AddLevel(Result, 'Debug', 'cfg', False, TArray<string>.Create('..\Debug', '..\Both', cInherit));
  AddLevel(Result, 'Release', 'cfg', False, TArray<string>.Create('..\Both', cInherit));
  Result.Active := 1;
end;

function ExpandFake(const ALevel: TAtlasPathLevel; const AText: string; out AResolved: string): Boolean;
begin
  AResolved := TAtlasPathExpansion.Combine(cProjectDir, AText);
  Result := Pos('$(', AResolved) = 0;
  if not Result then
  begin
    AResolved := '';
  end;
end;

function ProbeFake(const AFolder: string): TAtlasPathFolderFacts;
begin
  Result := Default(TAtlasPathFolderFacts);
  Result.Exists := True;
  Result.Sources := 2;
end;

/// <summary>Dienste mit Ordnerauswahl AFolder und Zwischenablage AClipboard; Kopiertes landet in ACopied.</summary>
function Services(const AFolder, AClipboard: string; var ACopied: string): TAtlasPathEditorServices;
var
  mCopied: ^string;
begin
  mCopied := @ACopied;
  Result := Default(TAtlasPathEditorServices);
  Result.Pick :=
    function(const AStart: string; out AResult: string): Boolean
    begin
      AResult := AFolder;
      Result := AFolder <> '';
    end;
  Result.ClipboardText :=
    function: string
    begin
      Result := AClipboard;
    end;
  Result.Copy :=
    procedure(AText: string)
    begin
      mCopied^ := AText;
    end;
end;

function NewDialog(AEditor: TAtlasPathEditor; const AServices: TAtlasPathEditorServices): TAtlasPathEditorDialog;
begin
  Result := TAtlasPathEditorDialog.CreateDialog(nil, AEditor, AServices, 'App');
  TAtlasDialogSmoke.Realize(Result);
end;

{ TAtlasPathEditorDialogTests }

procedure TAtlasPathEditorDialogTests.BuildsWithWindowAndOneRowPerEntry;
var
  mEditor: TAtlasPathEditor;
  mDialog: TAtlasPathEditorDialog;
  mCopied: string;
begin
  mCopied := '';
  mEditor := TAtlasPathEditor.Create(SearchSource, ExpandFake, ProbeFake);
  try
    mDialog := TAtlasPathEditorDialog.CreateDialog(nil, mEditor, Services('', '', mCopied), 'App');
    try
      Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
      Assert.AreEqual(3, mDialog.RowCount, 'zwei Ordner und der Verweis auf die Ebene darüber');
    finally
      mDialog.Free;
    end;
  finally
    mEditor.Free;
  end;
end;

procedure TAtlasPathEditorDialogTests.SelectLevelShowsThatLevelsRows;
var
  mEditor: TAtlasPathEditor;
  mDialog: TAtlasPathEditorDialog;
  mCopied: string;
begin
  mCopied := '';
  mEditor := TAtlasPathEditor.Create(SearchSource, ExpandFake, ProbeFake);
  try
    mDialog := NewDialog(mEditor, Services('', '', mCopied));
    try
      mDialog.SelectLevel(2);
      Assert.AreEqual(2, mDialog.RowCount, 'Release: ein Ordner und der Verweis');
      mDialog.SelectLevel(0);
      Assert.AreEqual(1, mDialog.RowCount, 'Basis: ein Ordner');
    finally
      mDialog.Free;
    end;
  finally
    mEditor.Free;
  end;
end;

procedure TAtlasPathEditorDialogTests.AddAppendsThePickedFolderBeforeTheInheritMarker;
var
  mEditor: TAtlasPathEditor;
  mDialog: TAtlasPathEditorDialog;
  mCopied: string;
begin
  mCopied := '';
  mEditor := TAtlasPathEditor.Create(SearchSource, ExpandFake, ProbeFake);
  try
    mDialog := NewDialog(mEditor, Services('..\New', '', mCopied));
    try
      mDialog.Perform(TAtlasPathAction.Add);
      Assert.AreEqual(4, mDialog.RowCount);
      Assert.AreEqual('..\New', mEditor.Entries[2], 'vor dem Verweis');
      Assert.AreEqual(cInherit, mEditor.Entries[3]);
    finally
      mDialog.Free;
    end;
  finally
    mEditor.Free;
  end;
end;

procedure TAtlasPathEditorDialogTests.RemoveTakesTheSelectedRow;
var
  mEditor: TAtlasPathEditor;
  mDialog: TAtlasPathEditorDialog;
  mCopied: string;
begin
  mCopied := '';
  mEditor := TAtlasPathEditor.Create(SearchSource, ExpandFake, ProbeFake);
  try
    mDialog := NewDialog(mEditor, Services('', '', mCopied));
    try
      mDialog.SelectRow(0);
      mDialog.Perform(TAtlasPathAction.Remove);
      Assert.AreEqual(2, mDialog.RowCount);
      Assert.AreEqual('..\Both', mEditor.Entries[0]);
    finally
      mDialog.Free;
    end;
  finally
    mEditor.Free;
  end;
end;

procedure TAtlasPathEditorDialogTests.MoveDownSwapsWithTheNextRow;
var
  mEditor: TAtlasPathEditor;
  mDialog: TAtlasPathEditorDialog;
  mCopied: string;
begin
  mCopied := '';
  mEditor := TAtlasPathEditor.Create(SearchSource, ExpandFake, ProbeFake);
  try
    mDialog := NewDialog(mEditor, Services('', '', mCopied));
    try
      mDialog.SelectRow(0);
      mDialog.Perform(TAtlasPathAction.MoveDown);
      Assert.AreEqual('..\Both', mEditor.Entries[0]);
      Assert.AreEqual('..\Debug', mEditor.Entries[1]);
    finally
      mDialog.Free;
    end;
  finally
    mEditor.Free;
  end;
end;

procedure TAtlasPathEditorDialogTests.PasteInsertsEveryItemOfTheClipboardList;
var
  mEditor: TAtlasPathEditor;
  mDialog: TAtlasPathEditorDialog;
  mCopied: string;
begin
  mCopied := '';
  mEditor := TAtlasPathEditor.Create(SearchSource, ExpandFake, ProbeFake);
  try
    mDialog := NewDialog(mEditor, Services('', 'a;b;c', mCopied));
    try
      mDialog.Perform(TAtlasPathAction.Paste);
      Assert.AreEqual(6, mDialog.RowCount, 'drei Einträge dazu');
      Assert.IsTrue(TAtlasPathList.Contains(mEditor.Entries, 'b'));
    finally
      mDialog.Free;
    end;
  finally
    mEditor.Free;
  end;
end;

procedure TAtlasPathEditorDialogTests.CopyHandsTheSelectedEntriesToTheClipboard;
var
  mEditor: TAtlasPathEditor;
  mDialog: TAtlasPathEditorDialog;
  mCopied: string;
begin
  mCopied := '';
  mEditor := TAtlasPathEditor.Create(SearchSource, ExpandFake, ProbeFake);
  try
    mDialog := NewDialog(mEditor, Services('', '', mCopied));
    try
      mDialog.SelectRow(1);
      mDialog.Perform(TAtlasPathAction.Copy);
      Assert.AreEqual('..\Both', mCopied);
    finally
      mDialog.Free;
    end;
  finally
    mEditor.Free;
  end;
end;

procedure TAtlasPathEditorDialogTests.ShareBringsTheEntryIntoTheOtherConfiguration;
var
  mEditor: TAtlasPathEditor;
  mDialog: TAtlasPathEditorDialog;
  mCopied: string;
begin
  mCopied := '';
  mEditor := TAtlasPathEditor.Create(SearchSource, ExpandFake, ProbeFake);
  try
    mDialog := NewDialog(mEditor, Services('', '', mCopied));
    try
      // „..\Debug“ steht nur in Debug.
      mDialog.SelectRow(0);
      mDialog.Perform(TAtlasPathAction.Share);
      mDialog.SelectLevel(2);
      Assert.AreEqual(3, mDialog.RowCount, 'Release hat den Eintrag jetzt auch');
      Assert.IsTrue(TAtlasPathList.Contains(mEditor.Entries, '..\Debug'));
      Assert.AreEqual(cInherit, mEditor.Entries[2], 'der Verweis bleibt hinten');
    finally
      mDialog.Free;
    end;
  finally
    mEditor.Free;
  end;
end;

procedure TAtlasPathEditorDialogTests.ShareOnTheBaseLevelNamesMissingCounterparts;
var
  mEditor: TAtlasPathEditor;
  mDialog: TAtlasPathEditorDialog;
  mCopied: string;
begin
  mCopied := '';
  mEditor := TAtlasPathEditor.Create(SearchSource, ExpandFake, ProbeFake);
  try
    mDialog := NewDialog(mEditor, Services('', '', mCopied));
    try
      mDialog.SelectLevel(0);
      mDialog.SelectRow(0);
      mDialog.Perform(TAtlasPathAction.Share);
      Assert.IsTrue(Pos(TAtlasPathEditorStrings.Text(TAtlasPathEditorTextId.NoPeers), mDialog.FooterText) > 0);
      Assert.AreEqual(1, mDialog.RowCount, 'nichts geändert');
    finally
      mDialog.Free;
    end;
  finally
    mEditor.Free;
  end;
end;

procedure TAtlasPathEditorDialogTests.FooterSummarizesTheChange;
var
  mEditor: TAtlasPathEditor;
  mDialog: TAtlasPathEditorDialog;
  mCopied: string;
begin
  mCopied := '';
  mEditor := TAtlasPathEditor.Create(SearchSource, ExpandFake, ProbeFake);
  try
    mDialog := NewDialog(mEditor, Services('', '', mCopied));
    try
      Assert.AreEqual(TAtlasPathEditorStrings.SummaryText(mEditor.Summary), mDialog.FooterText, 'ohne Änderung');
      mDialog.SelectRow(0);
      mDialog.Perform(TAtlasPathAction.Remove);
      Assert.AreEqual(TAtlasPathEditorStrings.SummaryText(mEditor.Summary), mDialog.FooterText);
      Assert.AreEqual(1, mEditor.Summary.Removed);
    finally
      mDialog.Free;
    end;
  finally
    mEditor.Free;
  end;
end;

end.
