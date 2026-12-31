/// <summary>Vervollständigung für Eingabefelder außerhalb des Editors (Debugger-Dialoge, „Auswerten“) mit eigenem
/// Popup.</summary>
/// <remarks>
/// Vervollständigung für Eingabefelder außerhalb des Editors (IAtlasExpressionCompletion, #538): ein Popup mit
/// Controller für das Feld, das gerade fragt (Debugger-Dialoge, Fenster „Auswerten“). Popup und Quelle entstehen
/// bei der ersten Anfrage; Quelle und Ablauf legt die Komposition an (Rollenmatrix: Providers nur dort). Nur im
/// Hauptthread; der Verlauf wird unter der Sperre auch im Hintergrund gelesen.</remarks>
unit Atlas.IDE.Editor.Completion.Hosting.Expression;

interface

uses
  System.SysUtils,
  System.SyncObjs,
  Atlas.Plugin.Completion.Contract,
  Atlas.IDE.Editor.Completion.Contract,
  Atlas.IDE.Editor.Completion.Hosting.Popup,
  Atlas.IDE.Base.Foundation.ExpressionCompletion;

type
  /// <summary>Quelle der Liste; AHistory liefert den Verlauf der letzten Anfrage (auch im Hintergrund), ACaption
  /// beschriftet ihn.</summary>
  TAtlasExpressionProviderFactory = reference to function(const AHistory: TFunc<TArray<string>>;
    const ACaption: string): IAtlasCompletionProvider;

  /// <summary>Vervollständigung für das Eingabefeld, das gerade fragt; Popup und Quelle entstehen bei der ersten
  /// Anfrage.</summary>
  TAtlasExpressionCompletion = class(TInterfacedObject, IAtlasExpressionCompletion)
  private
    FNewProvider: TAtlasExpressionProviderFactory;
    FNewController: TAtlasCompletionControllerFactory;
    FLock: TCriticalSection;
    FHistory: TArray<string>;
    FOnCommit: TProc<string>;
    FProvider: IAtlasCompletionProvider;
    FPopup: TAtlasCompletionPopup;
    FController: IAtlasCompletionController;
    /// <summary>Legt beim ersten Aufruf Quelle, Popup und Ablauf an und übernimmt Verlauf und Übernahme von
    /// ARequest.</summary>
    procedure Prepare(const ARequest: TAtlasExpressionRequest);
    /// <summary>Kopie des Verlaufs unter der Sperre; auch aus dem Hintergrund.</summary>
    function History: TArray<string>;
    /// <summary>Gibt den einzusetzenden Text von AItem an das fragende Feld.</summary>
    procedure Commit(const AItem: TAtlasCompletionItem);
  public
    /// <summary>ANewProvider legt die Quelle an, ANewController den Ablauf der Liste.</summary>
    constructor Create(const ANewProvider: TAtlasExpressionProviderFactory;
      const ANewController: TAtlasCompletionControllerFactory);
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

uses
  Atlas.IDE.Editor.Completion.Hosting.Settings;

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

{ TAtlasExpressionCompletion }

constructor TAtlasExpressionCompletion.Create(const ANewProvider: TAtlasExpressionProviderFactory;
  const ANewController: TAtlasCompletionControllerFactory);
begin
  inherited Create;
  FNewProvider := ANewProvider;
  FNewController := ANewController;
  FLock := TCriticalSection.Create;
end;

destructor TAtlasExpressionCompletion.Destroy;
begin
  if FController <> nil then
  begin
    FController.Close;
  end;
  FOnCommit := nil;
  FController := nil;
  FPopup.Free;
  // Wartet auf die Threads der Quelle; sie lesen den Verlauf unter der Sperre.
  FProvider := nil;
  FLock.Free;
  inherited;
end;

function TAtlasExpressionCompletion.History: TArray<string>;
begin
  FLock.Acquire;
  try
    Result := Copy(FHistory);
  finally
    FLock.Release;
  end;
end;

procedure TAtlasExpressionCompletion.Commit(const AItem: TAtlasCompletionItem);
begin
  if Assigned(FOnCommit) then
  begin
    FOnCommit(InsertOf(AItem));
  end;
end;

procedure TAtlasExpressionCompletion.Prepare(const ARequest: TAtlasExpressionRequest);
begin
  if FController = nil then
  begin
    // Die Beschriftung des Verlaufs bleibt die der ersten Anfrage.
    FProvider := FNewProvider(
      function: TArray<string>
      begin
        Result := History;
      end, ARequest.HistoryCaption);
    FreeAndNil(FPopup);
    FPopup := TAtlasCompletionPopup.Create(nil);
    FController := FNewController(FProvider, TAtlasCompletionViews.ViewOf(FPopup));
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
  FPopup.ManualListWidth := TAtlasCompletionListSettings.Current.ListWidth;
  FPopup.PanelWidthSetting := TAtlasCompletionListSettings.Current.PanelWidth;
  FPopup.PanelCollapsed := TAtlasCompletionListSettings.Current.PanelCollapsed;
  FPopup.Anchor := ARequest.Anchor;
  FOnCommit := ARequest.OnCommit;
  FLock.Acquire;
  try
    FHistory := Copy(ARequest.History);
  finally
    FLock.Release;
  end;
end;

function TAtlasExpressionCompletion.Active: Boolean;
begin
  Result := (FController <> nil) and FController.Active;
end;

function TAtlasExpressionCompletion.Visible: Boolean;
begin
  Result := (FController <> nil) and FController.Visible;
end;

function TAtlasExpressionCompletion.NeedsQuery(const APrefix: string): Boolean;
begin
  Result := (FController = nil) or FController.NeedsQuery(APrefix);
end;

procedure TAtlasExpressionCompletion.Start(const AContext: TAtlasContext;
  const ARequest: TAtlasExpressionRequest);
begin
  Prepare(ARequest);
  FController.Start(AContext);
end;

procedure TAtlasExpressionCompletion.Requery(const AContext: TAtlasContext;
  const ARequest: TAtlasExpressionRequest);
begin
  Prepare(ARequest);
  FController.Requery(AContext);
end;

procedure TAtlasExpressionCompletion.UpdatePrefix(const APrefix: string);
begin
  if FController <> nil then
  begin
    FController.UpdatePrefix(APrefix);
  end;
end;

procedure TAtlasExpressionCompletion.HandleKey(AKey: TAtlasExpressionKey);
begin
  if FController <> nil then
  begin
    FController.HandleKey(cKeys[AKey]);
  end;
end;

procedure TAtlasExpressionCompletion.Close;
begin
  FOnCommit := nil;
  if FController <> nil then
  begin
    FController.Close;
  end;
end;

end.
