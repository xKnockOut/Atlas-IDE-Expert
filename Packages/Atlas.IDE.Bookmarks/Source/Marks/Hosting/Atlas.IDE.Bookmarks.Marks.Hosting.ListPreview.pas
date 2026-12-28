/// <summary>Codevorschau beim Überfahren einer Liste: Tooltip mit Titel und Codeausschnitt nach ruhender
/// Maus.</summary>
/// <remarks>
/// Codevorschau beim Überfahren einer Liste (#2560), zuerst im Fenster
/// „Lesezeichen“: Bleibt die Maus cDelayMs auf einer Zeile, fragt die Vorschau
/// die Quelle (Titel und Codeausschnitt) und zeigt beides in einem Tooltip
/// (TAtlasTitledTip.ShowCode) unter der Zeile. Ein Zeitgeber prüft alle
/// cCheckMs, ob die Maus noch auf der Zeile bzw. dem Tooltip steht; sonst,
/// bei Esc und bei jedem Klick in die Liste verschwindet der Tooltip. Die
/// Quelle wird je Zeile höchstens einmal gefragt; Scrollen ist nicht gebremst,
/// weil erst die ruhende Maus etwas auslöst. Die Vorschau hängt sich an
/// OnMouseMove, OnMouseDown, OnKeyDown und OnInfoTip der Liste und ruft deren
/// bisherige Ereignisse weiter; sie gehört der Liste. Der Hinweis der Liste
/// (OnInfoTip) erschiene fast zugleich an derselben Stelle: Hat die Zeile eine
/// Vorschau, steht sein Text unter deren Titel, und der Hinweis bleibt aus.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Bookmarks.Marks.Hosting.ListPreview;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.ComCtrls,
  Vcl.ExtCtrls,
  Atlas.Text.TestSeam,
  Atlas.Plugin.Editor.Contract,
  Atlas.Vcl.Popup.TitledTip;

type
  /// <summary>Vorschau zur Zeile AIndex der Liste; False ohne (dann kein Tooltip).</summary>
  TAtlasListPreviewSource = reference to function(AIndex: Integer; out ATitle: string;
    out ACode: TAtlasCodeSnippet): Boolean;

  /// <summary>Farben und Editorschrift des IDE-Themas auf den Tooltip übertragen; AAt: Stelle in
  /// Bildschirmkoordinaten (Monitor und Zoom).</summary>
  TAtlasListPreviewStyle = reference to procedure(ATip: TAtlasTitledTip; const AAt: TRect);

  TAtlasListPreview = class(TComponent)
  public const
    /// <summary>So lange ruht die Maus auf einer Zeile, bevor die Vorschau erscheint.</summary>
    cDelayMs = 450;
    /// <summary>Takt der Prüfung, ob die Maus noch da ist.</summary>
    cCheckMs = 100;
  private
    FList: TListView;
    FSource: TAtlasListPreviewSource;
    FTip: TAtlasTitledTip;
    FTimer: TTimer;
    FIndex: Integer;
    /// <summary>Für die gemerkte Zeile hat ShowPreview den Tooltip schon gezeigt bzw. darauf verzichtet.</summary>
    FTried: Boolean;
    /// <summary>Die Quelle ist zur gemerkten Zeile gefragt; ihre Antwort steht in FTitle und FCode.</summary>
    FAsked: Boolean;
    FTitle: string;
    /// <summary>Codeausschnitt der gemerkten Zeile; leer ohne Vorschau.</summary>
    FCode: TAtlasCodeSnippet;
    FSince: UInt64;
    FItemRect: TRect;
    FCursorAt: TFunc<TPoint>;
    FStyle: TAtlasListPreviewStyle;
    FMouseMove: TMouseMoveEvent;
    FMouseDown: TMouseEvent;
    FKeyDown: TKeyEvent;
    FInfoTip: TLVInfoTipEvent;
    /// <summary>Maus über der Liste: reicht das Ereignis weiter und merkt die Zeile unter dem Mauszeiger.</summary>
    procedure ListMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    /// <summary>Klick in die Liste: versteckt den Tooltip und reicht das Ereignis weiter.</summary>
    procedure ListMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    /// <summary>Taste in der Liste: Esc versteckt nur den Tooltip, sonst verstecken und das Ereignis
    /// weiterreichen.</summary>
    procedure ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Hinweis einer Zeile: leer, wenn die Vorschau ihn mitzeigt.</summary>
    procedure ListInfoTip(Sender: TObject; Item: TListItem; var InfoTip: string);
    /// <summary>Hat die gemerkte Zeile eine Vorschau? Fragt die Quelle beim ersten Mal.</summary>
    function HasPreview: Boolean;
    /// <summary>Hinweis der Liste zur gemerkten Zeile; '' ohne.</summary>
    function HintText: string;
    /// <summary>Takt des Zeitgebers: prüft abgesichert, ob der Tooltip erscheinen oder verschwinden soll.</summary>
    procedure TimerTick(Sender: TObject);
    /// <summary>True, wenn APoint auf der gemerkten Zeile oder dem sichtbaren Tooltip liegt.</summary>
    function Stays(const APoint: TPoint): Boolean;
    /// <summary>Zeigt Titel, Hinweis und Codeausschnitt der Zeile unter ihr; ohne Vorschau nichts.</summary>
    procedure ShowPreview;
  public
    /// <summary>Hängt sich an AList (gehört ihr); ASource liefert die Vorschau einer Zeile.</summary>
    constructor Create(AList: TListView; const ASource: TAtlasListPreviewSource); reintroduce;
    destructor Destroy; override;
    /// <summary>Zeile AIndex überfahren, ihr Bereich AItem in Bildschirmkoordinaten; -1 = keine Zeile.</summary>
    procedure Hover(AIndex: Integer; const AItem: TRect);
    /// <summary>Zeitgeber: nach cDelayMs zeigen, außerhalb von Zeile und Tooltip ausblenden.</summary>
    procedure Check(ANow: UInt64);
    /// <summary>Tooltip ausblenden und die Zeile vergessen.</summary>
    procedure Hide;
    /// <summary>Tooltip der Vorschau.</summary>
    property Tip: TAtlasTitledTip read FTip;
    /// <summary>Überfahrene Zeile; -1 ohne.</summary>
    property HoveredIndex: Integer read FIndex;
    /// <summary>Lage der Maus (Bildschirm); Vorgabe Mouse.CursorPos, für Tests ersetzbar.</summary>
    [TestSeam]
    property CursorAt: TFunc<TPoint> read FCursorAt write FCursorAt;
    /// <summary>Stil des Tooltips vor dem Zeigen (in der IDE ihr Thema); nil = Vorgabe des Tooltips.</summary>
    property Style: TAtlasListPreviewStyle read FStyle write FStyle;
  end;

implementation

uses
  Winapi.Windows,
  Vcl.Forms,
  Atlas.Plugin.Diagnostics.Guard;

function MouseCursor: TPoint;
begin
  Result := Mouse.CursorPos;
end;

{ TAtlasListPreview }

constructor TAtlasListPreview.Create(AList: TListView; const ASource: TAtlasListPreviewSource);
begin
  inherited Create(AList);
  FList := AList;
  FSource := ASource;
  FIndex := -1;
  FCursorAt := MouseCursor;
  FTip := TAtlasTitledTip.Create(nil);
  FTip.GuardFeature := TAtlasFeature.Bookmarks;
  FTimer := TTimer.Create(Self);
  FTimer.Enabled := False;
  FTimer.Interval := cCheckMs;
  FTimer.OnTimer := TimerTick;
  FMouseMove := FList.OnMouseMove;
  FMouseDown := FList.OnMouseDown;
  FKeyDown := FList.OnKeyDown;
  FInfoTip := FList.OnInfoTip;
  FList.OnMouseMove := ListMouseMove;
  FList.OnMouseDown := ListMouseDown;
  FList.OnKeyDown := ListKeyDown;
  FList.OnInfoTip := ListInfoTip;
end;

destructor TAtlasListPreview.Destroy;
begin
  if FTimer <> nil then
  begin
    FTimer.Enabled := False;
  end;
  if (FList <> nil) and not (csDestroying in FList.ComponentState) then
  begin
    FList.OnMouseMove := FMouseMove;
    FList.OnMouseDown := FMouseDown;
    FList.OnKeyDown := FKeyDown;
    FList.OnInfoTip := FInfoTip;
  end;
  FTip.Free;
  inherited Destroy;
end;

procedure TAtlasListPreview.ListMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
var
  mItem: TListItem;
  mRect: TRect;
begin
  if Assigned(FMouseMove) then
  begin
    FMouseMove(Sender, Shift, X, Y);
  end;
  mItem := FList.GetItemAt(X, Y);
  if mItem = nil then
  begin
    Hover(-1, TRect.Empty);
    Exit;
  end;
  mRect := mItem.DisplayRect(drBounds);
  mRect.TopLeft := FList.ClientToScreen(mRect.TopLeft);
  mRect.BottomRight := FList.ClientToScreen(mRect.BottomRight);
  Hover(mItem.Index, mRect);
end;

procedure TAtlasListPreview.ListMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
  X, Y: Integer);
begin
  Hide;
  if Assigned(FMouseDown) then
  begin
    FMouseDown(Sender, Button, Shift, X, Y);
  end;
end;

procedure TAtlasListPreview.ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if FTip.IsShown and (Key = VK_ESCAPE) then
  begin
    Key := 0;
    Hide;
    Exit;
  end;
  Hide;
  if Assigned(FKeyDown) then
  begin
    FKeyDown(Sender, Key, Shift);
  end;
end;

procedure TAtlasListPreview.ListInfoTip(Sender: TObject; Item: TListItem; var InfoTip: string);
begin
  if Assigned(FInfoTip) then
  begin
    FInfoTip(Sender, Item, InfoTip);
  end;
  if (Item.Index = FIndex) and HasPreview then
  begin
    InfoTip := '';
  end;
end;

function TAtlasListPreview.HasPreview: Boolean;
begin
  if not FAsked then
  begin
    FAsked := True;
    if not Assigned(FSource) or not FSource(FIndex, FTitle, FCode) then
    begin
      FCode := TAtlasCodeSnippet.None;
    end;
  end;
  Result := not FCode.IsEmpty;
end;

function TAtlasListPreview.HintText: string;
begin
  Result := '';
  if Assigned(FInfoTip) and (FIndex < FList.Items.Count) then
  begin
    FInfoTip(FList, FList.Items[FIndex], Result);
  end;
end;

procedure TAtlasListPreview.TimerTick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Bookmarks,
    procedure
    begin
      Check(TThread.GetTickCount64);
    end);
end;

procedure TAtlasListPreview.Hover(AIndex: Integer; const AItem: TRect);
begin
  if AIndex = FIndex then
  begin
    Exit;
  end;
  Hide;
  if AIndex < 0 then
  begin
    Exit;
  end;
  FIndex := AIndex;
  FItemRect := AItem;
  FSince := TThread.GetTickCount64;
  FTimer.Enabled := True;
end;

function TAtlasListPreview.Stays(const APoint: TPoint): Boolean;
begin
  Result := PtInRect(FItemRect, APoint) or (FTip.IsShown and PtInRect(FTip.BoundsRect, APoint));
end;

procedure TAtlasListPreview.Check(ANow: UInt64);
begin
  if FIndex < 0 then
  begin
    FTimer.Enabled := False;
    Exit;
  end;
  if not Stays(FCursorAt()) then
  begin
    Hide;
    Exit;
  end;
  if not FTried and (ANow - FSince >= cDelayMs) then
  begin
    FTried := True;
    ShowPreview;
  end;
end;

procedure TAtlasListPreview.ShowPreview;
var
  mAt: TPoint;
begin
  if not HasPreview then
  begin
    Exit;
  end;
  mAt := Point(FItemRect.Left + FItemRect.Height, FItemRect.Bottom + 1);
  // Farben und Editorschrift des IDE-Themas, sonst hell im dunklen Editor.
  if Assigned(FStyle) then
  begin
    FStyle(FTip, TRect.Create(mAt, mAt));
  end;
  FTip.ShowCode(FTitle, HintText, FCode, mAt);
end;

procedure TAtlasListPreview.Hide;
begin
  FIndex := -1;
  FTried := False;
  FAsked := False;
  FTimer.Enabled := False;
  TAtlasTitledTip.HideShown(FTip);
end;

end.
