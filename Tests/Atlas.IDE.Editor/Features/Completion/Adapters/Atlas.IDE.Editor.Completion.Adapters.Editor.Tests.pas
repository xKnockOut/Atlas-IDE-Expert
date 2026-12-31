unit Atlas.IDE.Editor.Completion.Adapters.Editor.Tests;

// Tests für die Vervollständigung an CodeInsight-Manager und Vorlagen ohne IDE: Aufrufe gehen unverändert an die
// Vervollständigung der Sitzung.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Completion.Contract,
  Atlas.IDE.Editor.Completion.Contract;

type
  /// <summary>Nachgestellte Vervollständigung einer Sitzung; Log hält die Aufrufe fest.</summary>
  TFakeCompletionFeature = class(TInterfacedObject, IAtlasCompletionFeature)
  public
    Log: string;
    function Visible: Boolean;
    function Open(AAutomatic: Boolean): Boolean;
    function PlaceholdersActive: Boolean;
    function GuardPending: Boolean;
    procedure InsertSnippet(const AFileName: string; const ASnippet: TAtlasSnippet);
    procedure StartPlaceholders(const AFileName, ABefore: string; AOffset: Integer;
      const AExpansion: TAtlasSnippetExpansion);
    procedure Shutdown;
    procedure Release;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasCompletionEditorAdapterTests = class
  public
    [Test]
    procedure ManagerReachesFeature;
    [Test]
    procedure SnippetsReachFeature;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.CodeInsight,
  Atlas.IDE.Base.Foundation.Snippets,
  Atlas.IDE.Editor.Completion.Adapters.Editor;

{ TFakeCompletionFeature }

function TFakeCompletionFeature.Visible: Boolean;
begin
  Log := Log + 'visible;';
  Result := True;
end;

function TFakeCompletionFeature.Open(AAutomatic: Boolean): Boolean;
begin
  Log := Log + Format('open %d;', [Ord(AAutomatic)]);
  Result := True;
end;

function TFakeCompletionFeature.PlaceholdersActive: Boolean;
begin
  Log := Log + 'placeholders;';
  Result := True;
end;

function TFakeCompletionFeature.GuardPending: Boolean;
begin
  Log := Log + 'guard;';
  Result := True;
end;

procedure TFakeCompletionFeature.InsertSnippet(const AFileName: string; const ASnippet: TAtlasSnippet);
begin
  Log := Log + Format('insert %s;', [AFileName]);
end;

procedure TFakeCompletionFeature.StartPlaceholders(const AFileName, ABefore: string; AOffset: Integer;
  const AExpansion: TAtlasSnippetExpansion);
begin
  Log := Log + Format('start %s %s %d;', [AFileName, ABefore, AOffset]);
end;

procedure TFakeCompletionFeature.Shutdown;
begin
  Log := Log + 'shutdown;';
end;

procedure TFakeCompletionFeature.Release;
begin
  Log := Log + 'release;';
end;

{ TAtlasCompletionEditorAdapterTests }

procedure TAtlasCompletionEditorAdapterTests.ManagerReachesFeature;
var
  mFake: TFakeCompletionFeature;
  mFeature: IAtlasCompletionFeature;
  mEditor: IAtlasEditorCompletion;
begin
  mFake := TFakeCompletionFeature.Create;
  mFeature := mFake;
  mEditor := TAtlasEditorCompletionAdapter.Create(mFeature);
  Assert.IsTrue(mEditor.Open(True));
  Assert.IsTrue(mEditor.Visible);
  Assert.IsTrue(mEditor.PlaceholdersActive);
  Assert.IsTrue(mEditor.GuardPending);
  mEditor := nil;
  // Die Sitzung gibt das Feature frei, nicht der Adapter.
  Assert.AreEqual('open 1;visible;placeholders;guard;', mFake.Log);
end;

procedure TAtlasCompletionEditorAdapterTests.SnippetsReachFeature;
var
  mFake: TFakeCompletionFeature;
  mFeature: IAtlasCompletionFeature;
  mSnippets: IAtlasSnippetEditing;
begin
  mFake := TFakeCompletionFeature.Create;
  mFeature := mFake;
  mSnippets := TAtlasSnippetEditingAdapter.Create(mFeature);
  mSnippets.Insert('A.pas', Default(TAtlasSnippet));
  mSnippets.StartPlaceholders('A.pas', 'alt', 5, Default(TAtlasSnippetExpansion));
  Assert.AreEqual('insert A.pas;start A.pas alt 5;', mFake.Log);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCompletionEditorAdapterTests);

end.
