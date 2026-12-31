/// <summary>Vervollständigung für Eingabefelder außerhalb des Editors (Debugger-Dialoge, „Auswerten“) mit eigenem
/// Popup.</summary>
/// <remarks>
/// Stellt IAtlasExpressionCompletion bereit (#538): eine Liste für das Feld, das gerade fragt (Debugger-Dialoge,
/// Fenster „Auswerten“). Popup (IAtlasExpressionPopup, Hosting), Quelle und Ablauf entstehen bei der ersten Anfrage
/// über die Fabriken der Komposition. Nur im Hauptthread; der Verlauf wird unter der Sperre auch im Hintergrund
/// gelesen.</remarks>
unit Atlas.IDE.Editor.Completion.Adapters.Expression;

interface

uses
  System.SysUtils,
  System.SyncObjs,
  Atlas.Plugin.Completion.Contract,
  Atlas.IDE.Editor.Completion.Contract,
  Atlas.IDE.Base.Foundation.ExpressionCompletion;

type
  /// <summary>Vervollständigung für das Eingabefeld, das gerade fragt; Popup und Quelle entstehen bei der ersten
  /// Anfrage.</summary>
  TAtlasExpressionCompletionAdapter = class(TInterfacedObject, IAtlasExpressionCompletion)
  private
    FNewProvider: TAtlasExpressionProviderFactory;
    FNewPopup: TAtlasExpressionPopupFactory;
    FNewController: TAtlasCompletionControllerFactory;
    FLock: TCriticalSection;
    FHistory: TArray<string>;
    FOnCommit: TProc<string>;
    FProvider: IAtlasCompletionProvider;
    FPopup: IAtlasExpressionPopup;
    FController: IAtlasCompletionController;
    /// <summary>Legt Quelle, Popup und Ablauf an; ACaption beschriftet den Verlauf.</summary>
    procedure Open(const ACaption: string);
    /// <summary>Legt beim ersten Aufruf die Liste an und übernimmt Stelle, Verlauf und Übernahme von
    /// ARequest.</summary>
    procedure Prepare(const ARequest: TAtlasExpressionRequest);
    /// <summary>Kopie des Verlaufs unter der Sperre; auch aus dem Hintergrund.</summary>
    function History: TArray<string>;
    /// <summary>Gibt den einzusetzenden Text von AItem an das fragende Feld.</summary>
    procedure Commit(const AItem: TAtlasCompletionItem);
  public
    /// <summary>ANewProvider legt die Quelle an, ANewPopup das Popup, ANewController den Ablauf der
    /// Liste.</summary>
    constructor Create(const ANewProvider: TAtlasExpressionProviderFactory;
      const ANewPopup: TAtlasExpressionPopupFactory; const ANewController: TAtlasCompletionControllerFactory);
    destructor Destroy; override;
    /// <inheritdoc/>
    function Active: Boolean;
    /// <inheritdoc/>
    function Visible: Boolean;
    /// <inheritdoc/>
    function NeedsQuery(const APrefix: string): Boolean;
    /// <inheritdoc/>
    procedure Start(const AContext: TAtlasContext; const ARequest: TAtlasExpressionRequest);
    /// <inheritdoc/>
    procedure Requery(const AContext: TAtlasContext; const ARequest: TAtlasExpressionRequest);
    /// <inheritdoc/>
    procedure UpdatePrefix(const APrefix: string);
    /// <inheritdoc/>
    procedure HandleKey(AKey: TAtlasExpressionKey);
    /// <inheritdoc/>
    procedure Close;
  end;

implementation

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

constructor TAtlasExpressionCompletionAdapter.Create(const ANewProvider: TAtlasExpressionProviderFactory;
  const ANewPopup: TAtlasExpressionPopupFactory; const ANewController: TAtlasCompletionControllerFactory);
begin
  inherited Create;
  FNewProvider := ANewProvider;
  FNewPopup := ANewPopup;
  FNewController := ANewController;
  FLock := TCriticalSection.Create;
end;

destructor TAtlasExpressionCompletionAdapter.Destroy;
begin
  if FController <> nil then
  begin
    FController.Close;
  end;
  FOnCommit := nil;
  FController := nil;
  FPopup := nil;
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

procedure TAtlasExpressionCompletionAdapter.Open(const ACaption: string);
begin
  // Die Beschriftung des Verlaufs bleibt die der ersten Anfrage.
  FProvider := FNewProvider(
    function: TArray<string>
    begin
      Result := History;
    end, ACaption);
  FPopup := FNewPopup();
  FController := FNewController(FProvider, FPopup.View);
  FController.OnCommit :=
    procedure(const AItem: TAtlasCompletionItem)
    begin
      Commit(AItem);
    end;
  FPopup.Connect(
    procedure(APosition: Integer)
    begin
      FController.Select(APosition);
    end,
    procedure(APosition: Integer)
    begin
      FController.Select(APosition);
      FController.CommitSelected;
    end);
end;

procedure TAtlasExpressionCompletionAdapter.Prepare(const ARequest: TAtlasExpressionRequest);
begin
  if FController = nil then
  begin
    Open(ARequest.HistoryCaption);
  end;
  FPopup.Place(ARequest.Anchor);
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
