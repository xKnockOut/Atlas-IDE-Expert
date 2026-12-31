unit Atlas.IDE.Editor.Completion.Adapters.Expression.Tests;

// Tests für die Vervollständigung in Eingabefeldern (#538) mit nachgestelltem Popup: Anlegen bei der ersten Anfrage,
// Verlauf, Übernehmen per Taste und Maus, nach dem Schließen keine Übernahme mehr.

interface

uses
  System.SysUtils,
  System.Types,
  DUnitX.TestFramework,
  Atlas.Plugin.Completion.Contract,
  Atlas.IDE.Base.Foundation.ExpressionCompletion,
  Atlas.IDE.Editor.Completion.Contract;

type
  /// <summary>Quelle, die sofort die Einträge Alpha und Beta liefert.</summary>
  TFakeExpressionProvider = class(TInterfacedObject, IAtlasCompletionProvider)
  public
    procedure Query(const AContext: TAtlasContext; const ASink: IAtlasCompletionSink);
    procedure Cancel;
  end;

  /// <summary>Popup ohne Fenster.</summary>
  TFakeExpressionPopup = class(TInterfacedObject, IAtlasExpressionPopup, IAtlasCompletionView)
  public
    OnSelect: TProc<Integer>;
    OnAccept: TProc<Integer>;
    Anchor: TRect;
    Selected: Integer;
    Shown: Boolean;
    function View: IAtlasCompletionView;
    procedure Connect(const AOnSelect, AOnAccept: TProc<Integer>);
    procedure Place(const AAnchor: TRect);
    procedure ShowList(const AItems: TAtlasCompletionItems; const AOrder: TArray<Integer>; ASelected: Integer;
      const APattern: string);
    procedure HideList;
    procedure ShowEmpty(const APrefix: string; ATotal: Integer);
    function PageSize: Integer;
    procedure ShowChips(const ACounts: TAtlasChipCounts; AActive: TAtlasChip; AVisible: Boolean);
  end;

  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasExpressionCompletionAdapterTests = class
  private
    FPopup: TFakeExpressionPopup;
    FPopupRef: IAtlasExpressionPopup;
    FHistory: TFunc<TArray<string>>;
    FCaption: string;
    FCreated: Integer;
    FCommitted: string;
    FCompletion: IAtlasExpressionCompletion;
    /// <summary>Anfrage mit dem Verlauf AHistory.</summary>
    function Request(const AHistory: string): TAtlasExpressionRequest;
    /// <summary>Vervollständigung über die nachgestellten Teile.</summary>
    function NewCompletion: IAtlasExpressionCompletion;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure CreatesPartsOnFirstRequestOnly;
    [Test]
    procedure HistoryIsThatOfLastRequest;
    [Test]
    procedure KeysMoveAndCommit;
    [Test]
    procedure MouseCommitsPosition;
    [Test]
    procedure NoCommitAfterClose;
  end;

implementation

uses
  Atlas.IDE.Editor.Completion.Providers.Controller,
  Atlas.IDE.Editor.Completion.Adapters.Expression;

{ TFakeExpressionProvider }

procedure TFakeExpressionProvider.Query(const AContext: TAtlasContext; const ASink: IAtlasCompletionSink);
var
  mItems: TAtlasCompletionItems;
begin
  mItems := nil;
  SetLength(mItems, 2);
  mItems[0].Name := 'Alpha';
  mItems[1].Name := 'Beta';
  mItems[1].InsertText := 'Beta.Text';
  ASink.AddItems(mItems);
  ASink.Complete;
end;

procedure TFakeExpressionProvider.Cancel;
begin
  // Alles ist schon geliefert.
end;

{ TFakeExpressionPopup }

function TFakeExpressionPopup.View: IAtlasCompletionView;
begin
  Result := Self;
end;

procedure TFakeExpressionPopup.Connect(const AOnSelect, AOnAccept: TProc<Integer>);
begin
  OnSelect := AOnSelect;
  OnAccept := AOnAccept;
end;

procedure TFakeExpressionPopup.Place(const AAnchor: TRect);
begin
  Anchor := AAnchor;
end;

procedure TFakeExpressionPopup.ShowList(const AItems: TAtlasCompletionItems; const AOrder: TArray<Integer>;
  ASelected: Integer; const APattern: string);
begin
  Shown := True;
  Selected := ASelected;
end;

procedure TFakeExpressionPopup.HideList;
begin
  Shown := False;
end;

procedure TFakeExpressionPopup.ShowEmpty(const APrefix: string; ATotal: Integer);
begin
  Shown := False;
end;

function TFakeExpressionPopup.PageSize: Integer;
begin
  Result := 10;
end;

procedure TFakeExpressionPopup.ShowChips(const ACounts: TAtlasChipCounts; AActive: TAtlasChip; AVisible: Boolean);
begin
  // Eingabefelder haben keine Chips.
end;

{ TAtlasExpressionCompletionAdapterTests }

function TAtlasExpressionCompletionAdapterTests.NewCompletion: IAtlasExpressionCompletion;
var
  mProvider: TAtlasExpressionProviderFactory;
  mPopup: TAtlasExpressionPopupFactory;
  mController: TAtlasCompletionControllerFactory;
begin
  mProvider :=
    function(const AHistory: TFunc<TArray<string>>; const ACaption: string): IAtlasCompletionProvider
    begin
      Inc(FCreated);
      FHistory := AHistory;
      FCaption := ACaption;
      Result := TFakeExpressionProvider.Create;
    end;
  mPopup :=
    function: IAtlasExpressionPopup
    begin
      Result := FPopupRef;
    end;
  mController :=
    function(const AProvider: IAtlasCompletionProvider; const AView: IAtlasCompletionView): IAtlasCompletionController
    begin
      Result := TAtlasCompletionControllerProvider.Create(AProvider, AView, nil, nil);
    end;
  Result := TAtlasExpressionCompletionAdapter.Create(mProvider, mPopup, mController);
end;

procedure TAtlasExpressionCompletionAdapterTests.Setup;
begin
  FCreated := 0;
  FCommitted := '';
  FPopup := TFakeExpressionPopup.Create;
  FPopupRef := FPopup;
  FCompletion := NewCompletion;
end;

procedure TAtlasExpressionCompletionAdapterTests.TearDown;
begin
  FCompletion := nil;
  FHistory := nil;
  FPopupRef := nil;
  FCaption := '';
  FCommitted := '';
end;

function TAtlasExpressionCompletionAdapterTests.Request(const AHistory: string): TAtlasExpressionRequest;
begin
  Result := Default(TAtlasExpressionRequest);
  Result.Anchor := TRect.Create(1, 2, 3, 4);
  Result.History := TArray<string>.Create(AHistory);
  Result.HistoryCaption := AHistory;
  Result.OnCommit :=
    procedure(AText: string)
    begin
      FCommitted := AText;
    end;
end;

procedure TAtlasExpressionCompletionAdapterTests.CreatesPartsOnFirstRequestOnly;
begin
  Assert.IsFalse(FCompletion.Active);
  Assert.IsTrue(FCompletion.NeedsQuery('A'));
  Assert.AreEqual(0, FCreated);
  FCompletion.Start(Default(TAtlasContext), Request('eins'));
  FCompletion.Start(Default(TAtlasContext), Request('zwei'));
  Assert.AreEqual(1, FCreated);
  Assert.AreEqual('eins', FCaption);
  Assert.IsTrue(FCompletion.Visible);
  Assert.IsTrue(FPopup.Shown);
  Assert.AreEqual(3, FPopup.Anchor.Right);
end;

procedure TAtlasExpressionCompletionAdapterTests.HistoryIsThatOfLastRequest;
begin
  FCompletion.Start(Default(TAtlasContext), Request('eins'));
  FCompletion.Requery(Default(TAtlasContext), Request('zwei'));
  Assert.AreEqual('zwei', FHistory()[0]);
end;

procedure TAtlasExpressionCompletionAdapterTests.KeysMoveAndCommit;
begin
  FCompletion.Start(Default(TAtlasContext), Request('eins'));
  FCompletion.HandleKey(TAtlasExpressionKey.Down);
  Assert.AreEqual(1, FPopup.Selected);
  FCompletion.HandleKey(TAtlasExpressionKey.Accept);
  Assert.AreEqual('Beta.Text', FCommitted);
  Assert.IsFalse(FCompletion.Active);
end;

procedure TAtlasExpressionCompletionAdapterTests.MouseCommitsPosition;
begin
  FCompletion.Start(Default(TAtlasContext), Request('eins'));
  FPopup.OnSelect(1);
  Assert.AreEqual(1, FPopup.Selected);
  FPopup.OnAccept(0);
  Assert.AreEqual('Alpha', FCommitted);
end;

procedure TAtlasExpressionCompletionAdapterTests.NoCommitAfterClose;
begin
  FCompletion.Start(Default(TAtlasContext), Request('eins'));
  FCompletion.Close;
  Assert.IsFalse(FCompletion.Active);
  Assert.IsFalse(FPopup.Shown);
  FPopup.OnAccept(0);
  Assert.AreEqual('', FCommitted);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasExpressionCompletionAdapterTests);

end.
