unit Atlas.IDE.Analysis.SymbolPath.Hosting.Suggestions.Tests;

// Tests für die Vorschläge unter den Feldern „Von“ und „Nach“ (TAtlasSymbolPathSuggestions): Die Pause nach dem
// letzten Tastendruck endet mit dem Schließen der Liste.

interface

uses
  DUnitX.TestFramework,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.IDE.Analysis.SymbolPath.Hosting.Suggestions;

type
  [TestFixture]
  [Category('Atlas.IDE.Analysis')]
  TAtlasSymbolPathSuggestionsTests = class
  private
    FForm: TForm;
    FEdit: TEdit;
    FSuggestions: TAtlasSymbolPathSuggestions;
    FTimer: TTimer;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    /// <summary>Nach dem Übernehmen holt die Pause keine Vorschläge mehr: Die Liste ginge sonst wieder auf.</summary>
    [Test]
    procedure TakingStopsTheDelayedSearch;
    /// <summary>Esc schließt die Liste auch dann endgültig, wenn die Pause noch läuft.</summary>
    [Test]
    procedure HidingStopsTheDelayedSearch;
  end;

implementation

uses
  System.Classes;

{ TAtlasSymbolPathSuggestionsTests }

procedure TAtlasSymbolPathSuggestionsTests.SetUp;
var
  mIndex: Integer;
begin
  FForm := TForm.CreateNew(nil);
  FEdit := TEdit.Create(FForm);
  FEdit.Parent := FForm;
  FSuggestions := TAtlasSymbolPathSuggestions.CreateIn(FForm,
    function(const APattern: string): TArray<string>
    begin
      Result := TArray<string>.Create('TKundenForm');
    end, 200, 100);
  FSuggestions.Attach(FEdit);
  for mIndex := 0 to FSuggestions.ComponentCount - 1 do
  begin
    if FSuggestions.Components[mIndex] is TTimer then
    begin
      FTimer := TTimer(FSuggestions.Components[mIndex]);
    end;
  end;
  FEdit.Text := 'TKunden';
  FSuggestions.Show(FEdit);
end;

procedure TAtlasSymbolPathSuggestionsTests.TearDown;
begin
  FForm.Free;
  FForm := nil;
  FEdit := nil;
  FSuggestions := nil;
  FTimer := nil;
end;

procedure TAtlasSymbolPathSuggestionsTests.TakingStopsTheDelayedSearch;
begin
  Assert.IsTrue(FTimer.Enabled, 'Tippen startet die Pause');
  Assert.IsTrue(FSuggestions.List.Visible);
  FSuggestions.Take;
  Assert.AreEqual('TKundenForm', FEdit.Text);
  Assert.IsFalse(FTimer.Enabled, 'übernommen');
end;

procedure TAtlasSymbolPathSuggestionsTests.HidingStopsTheDelayedSearch;
begin
  FSuggestions.Hide;
  Assert.IsFalse(FSuggestions.List.Visible);
  Assert.IsFalse(FTimer.Enabled, 'geschlossen');
end;

end.
