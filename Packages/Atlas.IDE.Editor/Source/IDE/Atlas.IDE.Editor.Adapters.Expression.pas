unit Atlas.IDE.Editor.Adapters.Expression;

// Vervollständigung für Eingabefelder außerhalb des Editors (IAtlasExpressionCompletion, #538): ein Popup mit
// Controller für das Feld, das gerade fragt (Debugger-Dialoge, Fenster „Auswerten“). Popup und Quelle entstehen
// bei der ersten Anfrage; die Quelle legt die Komposition an (Rollenmatrix: Providers nur dort). Nur im
// Hauptthread; der Verlauf wird unter der Sperre auch im Hintergrund gelesen.

interface

uses
  System.SysUtils,
  System.SyncObjs,
  Atlas.Plugin.Completion.Contract,
  Atlas.IDE.Editor.Completion.Contract,
  Atlas.IDE.Editor.Completion.Controller,
  Atlas.IDE.Editor.Completion.Hosting.Popup,
  Atlas.IDE.Base.Foundation.ExpressionCompletion;

type
  /// <summary>Quelle der Liste; AHistory liefert den Verlauf der letzten Anfrage (auch im Hintergrund), ACaption
  /// beschriftet ihn.</summary>
  TAtlasExpressionProviderFactory = reference to function(const AHistory: TFunc<TArray<string>>;
    const ACaption: string): IAtlasCompletionProvider;

  TAtlasExpressionCompletionAdapter = class(TInterfacedObject, IAtlasExpressionCompletion)
  private
    FNewProvider: TAtlasExpressionProviderFactory;
    FLock: TCriticalSection;
    FHistory: TArray<string>;
    FOnCommit: TProc<string>;
    FProvider: IAtlasCompletionProvider;
    FPopup: TAtlasCompletionPopup;
    FController: TAtlasCompletionController;
    procedure Prepare(const ARequest: TAtlasExpressionRequest);
    function History: TArray<string>;
    procedure Commit(const AItem: TAtlasCompletionItem);
  public
    constructor Create(const ANewProvider: TAtlasExpressionProviderFactory);
    destructor Destroy; override;
    function Active: Boolean;
    function Visible: Boolean;
    function NeedsQuery(const APrefix: string): Boolean;
    procedure Start(const AContext: TAtlasContext; const ARequest: TAtlasExpressionRequest);
    procedure Requery(const AContext: TAtlasContext; const ARequest: TAtlasExpressionRequest);
    procedure UpdatePrefix(const APrefix: string);
    procedure HandleKey(AKey: TAtlasExpressionKey);
    procedure Close;
  end;

implementation

uses
  Atlas.IDE.EditorSettings.Reader;

const
  cKeys: array[TAtlasExpressionKey] of TAtlasNavigationKey = (TAtlasNavigationKey.Up, TAtlasNavigationKey.Down,
    TAtlasNavigationKey.PageUp, TAtlasNavigationKey.PageDown, TAtlasNavigationKey.Accept,
    TAtlasNavigationKey.Cancel);

/// <summary>Einzusetzender Text eines Eintrags: InsertText, sonst Name.</summary>
function InsertOf(const AItem: TAtlasCompletionItem): string;
begin
  Result := AItem.InsertText;
  if Result = '' then
  begin
    Result := AItem.Name;
  end;
end;

{ TAtlasExpressionCompletionAdapter }

constructor TAtlasExpressionCompletionAdapter.Create(const ANewProvider: TAtlasExpressionProviderFactory);
begin
  inherited Create;
  FNewProvider := ANewProvider;
  FLock := TCriticalSection.Create;
end;

destructor TAtlasExpressionCompletionAdapter.Destroy;
begin
  if FController <> nil then
  begin
    FController.Close;
  end;
  FOnCommit := nil;
  FController.Free;
  FPopup.Free;
  // Wartet auf die Threads der Quelle; sie lesen den Verlauf unter der Sperre.
  FProvider := nil;
  FLock.Free;
  inherited;
end;

function TAtlasExpressionCompletionAdapter.History: TArray<string>;
begin
  FLock.Acquire;
  try
    Result := Copy(FHistory);
  finally
    FLock.Release;
  end;
end;

procedure TAtlasExpressionCompletionAdapter.Commit(const AItem: TAtlasCompletionItem);
begin
  if Assigned(FOnCommit) then
  begin
    FOnCommit(InsertOf(AItem));
  end;
end;

procedure TAtlasExpressionCompletionAdapter.Prepare(const ARequest: TAtlasExpressionRequest);
begin
  if FController = nil then
  begin
    // Die Beschriftung des Verlaufs bleibt die der ersten Anfrage.
    FProvider := FNewProvider(
      function: TArray<string>
      begin
        Result := History;
      end, ARequest.HistoryCaption);
    FPopup := TAtlasCompletionPopup.Create(nil);
    FController := TAtlasCompletionController.Create(FProvider, TAtlasCompletionViews.ViewOf(FPopup));
    FController.OnCommit :=
      procedure(const AItem: TAtlasCompletionItem)
      begin
        Commit(AItem);
      end;
    FPopup.OnSelect :=
      procedure(APosition: Integer)
      begin
        FController.Select(APosition);
      end;
    FPopup.OnAccept :=
      procedure(APosition: Integer)
      begin
        FController.Select(APosition);
        FController.CommitSelected;
      end;
  end;
  FPopup.ManualListWidth := TAtlasEditorSettings.Current.ListWidth;
  FPopup.PanelWidthSetting := TAtlasEditorSettings.Current.PanelWidth;
  FPopup.PanelCollapsed := TAtlasEditorSettings.Current.PanelCollapsed;
  FPopup.Anchor := ARequest.Anchor;
  FOnCommit := ARequest.OnCommit;
  FLock.Acquire;
  try
    FHistory := Copy(ARequest.History);
  finally
    FLock.Release;
  end;
end;

function TAtlasExpressionCompletionAdapter.Active: Boolean;
begin
  Result := (FController <> nil) and FController.Active;
end;

function TAtlasExpressionCompletionAdapter.Visible: Boolean;
begin
  Result := (FController <> nil) and FController.Visible;
end;

function TAtlasExpressionCompletionAdapter.NeedsQuery(const APrefix: string): Boolean;
begin
  Result := (FController = nil) or FController.NeedsQuery(APrefix);
end;

procedure TAtlasExpressionCompletionAdapter.Start(const AContext: TAtlasContext;
  const ARequest: TAtlasExpressionRequest);
begin
  Prepare(ARequest);
  FController.Start(AContext);
end;

procedure TAtlasExpressionCompletionAdapter.Requery(const AContext: TAtlasContext;
  const ARequest: TAtlasExpressionRequest);
begin
  Prepare(ARequest);
  FController.Requery(AContext);
end;

procedure TAtlasExpressionCompletionAdapter.UpdatePrefix(const APrefix: string);
begin
  if FController <> nil then
  begin
    FController.UpdatePrefix(APrefix);
  end;
end;

procedure TAtlasExpressionCompletionAdapter.HandleKey(AKey: TAtlasExpressionKey);
begin
  if FController <> nil then
  begin
    FController.HandleKey(cKeys[AKey]);
  end;
end;

procedure TAtlasExpressionCompletionAdapter.Close;
begin
  FOnCommit := nil;
  if FController <> nil then
  begin
    FController.Close;
  end;
end;

end.
