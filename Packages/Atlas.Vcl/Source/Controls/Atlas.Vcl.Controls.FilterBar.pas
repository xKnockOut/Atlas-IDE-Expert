/// <summary>Filter- bzw. Suchleiste über einer Liste oder einem Baum: Eingabefeld mit Platzhalter, das erst nach einer
/// Tipppause filtert.</summary>
/// <remarks>
/// Filter- bzw. Suchleiste über einer Liste oder einem Baum: ein Eingabefeld mit Platzhalter, das erst filtert, wenn
/// eine Weile nichts mehr getippt wurde. Fenster bauten das je selbst (TPanel, TEdit mit TextHint, TTimer, OnKeyDown)
/// und unterschieden sich in Kleinigkeiten: mal startete Eingabe die Suche sofort, mal blieb der Zeitgeber nach dem
/// Schließen aktiv, mal leerte Esc das Feld nicht, sondern schloss gleich das Fenster.
/// - Edit füllt die Leiste (alClient, mit Rand); weitere Steuerelemente (Kästchen, Knöpfe) legt der Aufrufer mit alLeft
///   bzw. alRight in die Leiste.
/// - Eingabe startet den Zeitgeber neu (Delay, Vorgabe cDelayMs); läuft er ab, kommt OnFilter bzw. DoFilter.
/// - Delay 0 filtert bei jeder Eingabe sofort (die meisten Listenfilter: Tests setzen Text und prüfen gleich).
/// - Enter: OnAccept, ohne Handler sofort filtern. Esc (EscMode Clear): leert ein nicht leeres Feld und verschluckt die
///   Taste nur dann, damit ein leeres Feld Esc an das Fenster weitergibt; PassThrough: Esc geht immer an das Fenster
///   (Dialog schließen). PassEnter: Enter geht an das Fenster (Standardknopf eines Dialogs). Pfeil runter geht in
///   ListTarget, wenn die Liste sichtbar und fokussierbar ist. OnEditKeyDown kommt vor allem anderen; setzt es Key auf
///   0, bleibt die Taste dort. Die Zuordnung rechnet KeyAction (rein, getestet). Enter und Esc piepen nicht.
/// - Restart: Aufrufer stoßen nach geänderten Optionen (Kästchen) dieselbe Verzögerung an.
/// - Der Zeitgeber steht im Destruktor still, damit nach dem Freigeben nichts mehr filtert.</remarks>
unit Atlas.Vcl.Controls.FilterBar;

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls;

type
{$SCOPEDENUMS ON}
  /// <summary>Was eine Taste im Filterfeld auslöst: nichts, Enter-Aktion, Feld leeren, in die Liste.</summary>
  TAtlasFilterKey = (None, Run, Clear, List);
  /// <summary>Esc im Filterfeld: leeren (leeres Feld gibt weiter) oder immer an das Fenster.</summary>
  TAtlasFilterEsc = (Clear, PassThrough);
{$SCOPEDENUMS OFF}

  TAtlasFilterBar = class(TPanel)
  public const
    /// <summary>So lange nach der letzten Eingabe startet der Filter (ms).</summary>
    cDelayMs = 300;
  private
    FEdit: TEdit;
    FTimer: TTimer;
    FOnFilter: TNotifyEvent;
    FOnAccept: TNotifyEvent;
    FOnEditKeyDown: TKeyEvent;
    FListTarget: TWinControl;
    FEscMode: TAtlasFilterEsc;
    FPassEnter: Boolean;
    /// <summary>Wartezeit nach der letzten Eingabe bis zum Filtern in ms, aus dem Zeitgeber.</summary>
    function GetDelay: Cardinal;
    /// <summary>Setzt die Wartezeit bis zum Filtern in ms; 0 filtert bei jeder Eingabe sofort.</summary>
    procedure SetDelay(AValue: Cardinal);
    /// <summary>Setzt Liste bzw. Baum für Pfeil runter und meldet sich für deren Freigabe an; nil = keine.</summary>
    procedure SetListTarget(AValue: TWinControl);
    /// <summary>Text geändert: Verzögerung bis zum Filtern neu starten.</summary>
    procedure EditChange(Sender: TObject);
    /// <summary>Tastenbehandlung des Felds nach KeyAction: Enter führt aus, Esc leert, Pfeil runter springt in
    /// ListTarget. OnEditKeyDown kommt zuerst und kann sie mit Key = 0 übergehen; mit PassEnter bleibt Enter beim
    /// Fenster.</summary>
    procedure EditKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Verschluckt das Zeichen von Enter (außer mit PassEnter) und von Esc im Modus Clear, damit kein
    /// Signalton kommt.</summary>
    procedure EditKeyPress(Sender: TObject; var Key: Char);
    /// <summary>Verzögerung abgelaufen: sofort filtern.</summary>
    procedure TimerFired(Sender: TObject);
  protected
    /// <summary>Filter anwenden; ruft OnFilter.</summary>
    procedure DoFilter; virtual;
    /// <summary>Enter: OnAccept, ohne Handler sofort filtern.</summary>
    procedure DoAccept; virtual;
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// <summary>Taste AKey mit AShift bei Text im Feld (AHasText), Esc wie bei EscMode Clear, ohne Liste.</summary>
    class function KeyAction(AKey: Word; AShift: TShiftState; AHasText: Boolean): TAtlasFilterKey; overload; static;
    /// <summary>Taste AKey mit AShift bei Text im Feld (AHasText), Esc nach AEsc, mit erreichbarer Liste (AHasList).
    /// </summary>
    class function KeyAction(AKey: Word; AShift: TShiftState; AHasText: Boolean; AEsc: TAtlasFilterEsc;
      AHasList: Boolean): TAtlasFilterKey; overload; static;
    /// <summary>Verzögerung neu anstoßen (etwa nach geänderten Optionen); bei Delay 0 sofort filtern.</summary>
    procedure Restart;
    /// <summary>Sofort filtern, ohne Verzögerung.</summary>
    procedure FilterNow;
    /// <summary>Fokus ins Feld und Text markieren, wenn möglich.</summary>
    procedure FocusFilter;
    /// <summary>Getrimmter Text des Felds.</summary>
    function FilterText: string;
    /// <summary>Höhe der Leiste auf das Feld samt Rand setzen (Leiste mit alTop statt eines Felds mit alTop).</summary>
    procedure FitToEdit;
    /// <summary>Eingabefeld der Leiste mit Platzhalter (TextHint); gehört der Leiste.</summary>
    property Edit: TEdit read FEdit;
    /// <summary>Wartezeit nach der letzten Eingabe bis OnFilter in ms, Standard cDelayMs; 0 = sofort.</summary>
    property Delay: Cardinal read GetDelay write SetDelay;
    /// <summary>Liste bzw. Baum, in den Pfeil runter geht (nil: keine).</summary>
    property ListTarget: TWinControl read FListTarget write SetListTarget;
    /// <summary>Verhalten von Esc: Clear leert das Feld (leeres Feld gibt Esc weiter), PassThrough gibt Esc immer an
    /// das Fenster.</summary>
    property EscMode: TAtlasFilterEsc read FEscMode write FEscMode;
    /// <summary>Enter nicht behandeln, sondern an das Fenster geben (Standardknopf eines Dialogs).</summary>
    property PassEnter: Boolean read FPassEnter write FPassEnter;
    /// <summary>Gerufen, wenn gefiltert werden soll (nach der Verzögerung, über FilterNow oder Enter ohne OnAccept);
    /// FilterText liefert den Text.</summary>
    property OnFilter: TNotifyEvent read FOnFilter write FOnFilter;
    /// <summary>Eigene Enter-Aktion; ohne Handler filtert Enter sofort.</summary>
    property OnAccept: TNotifyEvent read FOnAccept write FOnAccept;
    /// <summary>Kommt vor der eigenen Tastenbehandlung; Key auf 0 setzen, um sie zu übergehen.</summary>
    property OnEditKeyDown: TKeyEvent read FOnEditKeyDown write FOnEditKeyDown;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils;

{ TAtlasFilterBar }

constructor TAtlasFilterBar.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  BevelOuter := bvNone;
  ShowCaption := False;
  ParentBackground := True;
  FEdit := TEdit.Create(Self);
  FEdit.Parent := Self;
  FEdit.Align := alClient;
  FEdit.AlignWithMargins := True;
  FEdit.OnChange := EditChange;
  FEdit.OnKeyDown := EditKeyDown;
  FEdit.OnKeyPress := EditKeyPress;
  FTimer := TTimer.Create(Self);
  FTimer.Enabled := False;
  FTimer.Interval := cDelayMs;
  FTimer.OnTimer := TimerFired;
end;

destructor TAtlasFilterBar.Destroy;
begin
  if FTimer <> nil then
  begin
    FTimer.Enabled := False;
  end;
  inherited Destroy;
end;

class function TAtlasFilterBar.KeyAction(AKey: Word; AShift: TShiftState; AHasText: Boolean): TAtlasFilterKey;
begin
  Result := KeyAction(AKey, AShift, AHasText, TAtlasFilterEsc.Clear, False);
end;

class function TAtlasFilterBar.KeyAction(AKey: Word; AShift: TShiftState; AHasText: Boolean; AEsc: TAtlasFilterEsc;
  AHasList: Boolean): TAtlasFilterKey;
begin
  Result := TAtlasFilterKey.None;
  if AShift <> [] then
  begin
    Exit;
  end;
  if AKey = VK_RETURN then
  begin
    Result := TAtlasFilterKey.Run;
  end
  else if (AKey = VK_ESCAPE) and AHasText and (AEsc = TAtlasFilterEsc.Clear) then
  begin
    Result := TAtlasFilterKey.Clear;
  end
  else if (AKey = VK_DOWN) and AHasList then
  begin
    Result := TAtlasFilterKey.List;
  end;
end;

function TAtlasFilterBar.GetDelay: Cardinal;
begin
  Result := FTimer.Interval;
end;

procedure TAtlasFilterBar.SetDelay(AValue: Cardinal);
begin
  FTimer.Interval := AValue;
end;

procedure TAtlasFilterBar.SetListTarget(AValue: TWinControl);
begin
  if FListTarget <> nil then
  begin
    FListTarget.RemoveFreeNotification(Self);
  end;
  FListTarget := AValue;
  if FListTarget <> nil then
  begin
    FListTarget.FreeNotification(Self);
  end;
end;

procedure TAtlasFilterBar.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited Notification(AComponent, Operation);
  if (Operation = opRemove) and (AComponent = FListTarget) then
  begin
    FListTarget := nil;
  end;
end;

procedure TAtlasFilterBar.Restart;
begin
  FTimer.Enabled := False;
  if FTimer.Interval = 0 then
  begin
    DoFilter;
    Exit;
  end;
  FTimer.Enabled := True;
end;

procedure TAtlasFilterBar.FilterNow;
begin
  FTimer.Enabled := False;
  DoFilter;
end;

procedure TAtlasFilterBar.DoFilter;
begin
  if Assigned(FOnFilter) then
  begin
    FOnFilter(Self);
  end;
end;

procedure TAtlasFilterBar.DoAccept;
begin
  if Assigned(FOnAccept) then
  begin
    FTimer.Enabled := False;
    FOnAccept(Self);
  end
  else
  begin
    FilterNow;
  end;
end;

function TAtlasFilterBar.FilterText: string;
begin
  Result := Trim(FEdit.Text);
end;

procedure TAtlasFilterBar.FitToEdit;
begin
  if FEdit.AlignWithMargins then
  begin
    Height := FEdit.Height + FEdit.Margins.Top + FEdit.Margins.Bottom;
  end
  else
  begin
    Height := FEdit.Height;
  end;
end;

procedure TAtlasFilterBar.FocusFilter;
begin
  if FEdit.CanFocus and FEdit.Showing then
  begin
    FEdit.SetFocus;
    FEdit.SelectAll;
  end;
end;

procedure TAtlasFilterBar.EditChange(Sender: TObject);
begin
  Restart;
end;

procedure TAtlasFilterBar.EditKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
var
  mHasList: Boolean;
begin
  if Assigned(FOnEditKeyDown) then
  begin
    FOnEditKeyDown(Sender, Key, Shift);
    if Key = 0 then
    begin
      Exit;
    end;
  end;
  if FPassEnter and (Key = VK_RETURN) then
  begin
    Exit;
  end;
  mHasList := (FListTarget <> nil) and FListTarget.Showing and FListTarget.CanFocus;
  case KeyAction(Key, Shift, FEdit.Text <> '', FEscMode, mHasList) of
    TAtlasFilterKey.Run:
      begin
        Key := 0;
        DoAccept;
      end;
    TAtlasFilterKey.Clear:
      begin
        Key := 0;
        FEdit.Text := '';
      end;
    TAtlasFilterKey.List:
      begin
        Key := 0;
        FListTarget.SetFocus;
      end;
  end;
end;

procedure TAtlasFilterBar.EditKeyPress(Sender: TObject; var Key: Char);
begin
  if ((Key = #13) and not FPassEnter) or ((Key = #27) and (FEscMode = TAtlasFilterEsc.Clear)) then
  begin
    Key := #0;
  end;
end;

procedure TAtlasFilterBar.TimerFired(Sender: TObject);
begin
  FilterNow;
end;

end.
