unit Atlas.Vcl.Controls.FilterBar;

// Filter- bzw. Suchleiste über einer Liste oder einem Baum: ein Eingabefeld mit Platzhalter, das erst filtert, wenn eine
// Weile nichts mehr getippt wurde. Fenster bauten das je selbst (TPanel, TEdit mit TextHint, TTimer, OnKeyDown) und
// unterschieden sich in Kleinigkeiten: mal startete Eingabe die Suche sofort, mal blieb der Zeitgeber nach dem
// Schließen aktiv, mal leerte Esc das Feld nicht, sondern schloss gleich das Fenster.
// - Edit füllt die Leiste (alClient, mit Rand); weitere Steuerelemente (Kästchen, Knöpfe) legt der Aufrufer mit alLeft
//   bzw. alRight in die Leiste.
// - Eingabe startet den Zeitgeber neu (Delay, Vorgabe cDelayMs); läuft er ab, kommt OnFilter bzw. DoFilter.
// - Enter filtert sofort; Esc leert ein nicht leeres Feld (und verschluckt die Taste nur dann, damit ein leeres Feld
//   Esc an das Fenster weitergibt). Die Zuordnung rechnet KeyAction (rein, getestet).
// - Delay 0 filtert bei jeder Eingabe sofort (die meisten Listenfilter: Tests setzen Text und prüfen gleich).
// - Restart: Aufrufer stoßen nach geänderten Optionen (Kästchen) dieselbe Verzögerung an.
// - Der Zeitgeber steht im Destruktor still, damit nach dem Freigeben nichts mehr filtert.

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls;

type
{$SCOPEDENUMS ON}
  /// <summary>Was eine Taste im Filterfeld auslöst: nichts, sofort filtern, Feld leeren.</summary>
  TAtlasFilterKey = (None, Run, Clear);
{$SCOPEDENUMS OFF}

  TAtlasFilterBar = class(TPanel)
  public const
    /// <summary>So lange nach der letzten Eingabe startet der Filter (ms).</summary>
    cDelayMs = 300;
  private
    FEdit: TEdit;
    FTimer: TTimer;
    FOnFilter: TNotifyEvent;
    function GetDelay: Cardinal;
    procedure SetDelay(AValue: Cardinal);
    procedure EditChange(Sender: TObject);
    procedure EditKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure TimerFired(Sender: TObject);
  protected
    /// <summary>Filter anwenden; ruft OnFilter.</summary>
    procedure DoFilter; virtual;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// <summary>Taste AKey mit AShift bei Text im Feld (AHasText).</summary>
    class function KeyAction(AKey: Word; AShift: TShiftState; AHasText: Boolean): TAtlasFilterKey; static;
    /// <summary>Verzögerung neu anstoßen (etwa nach geänderten Optionen); bei Delay 0 sofort filtern.</summary>
    procedure Restart;
    /// <summary>Sofort filtern, ohne Verzögerung.</summary>
    procedure FilterNow;
    /// <summary>Fokus ins Feld und Text markieren, wenn möglich.</summary>
    procedure FocusFilter;
    /// <summary>Getrimmter Text des Felds.</summary>
    function FilterText: string;
    property Edit: TEdit read FEdit;
    property Delay: Cardinal read GetDelay write SetDelay;
    property OnFilter: TNotifyEvent read FOnFilter write FOnFilter;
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
  Result := TAtlasFilterKey.None;
  if AShift <> [] then
  begin
    Exit;
  end;
  if AKey = VK_RETURN then
  begin
    Result := TAtlasFilterKey.Run;
  end
  else if (AKey = VK_ESCAPE) and AHasText then
  begin
    Result := TAtlasFilterKey.Clear;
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

function TAtlasFilterBar.FilterText: string;
begin
  Result := Trim(FEdit.Text);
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
begin
  case KeyAction(Key, Shift, FEdit.Text <> '') of
    TAtlasFilterKey.Run:
      begin
        Key := 0;
        FilterNow;
      end;
    TAtlasFilterKey.Clear:
      begin
        Key := 0;
        FEdit.Text := '';
      end;
  end;
end;

procedure TAtlasFilterBar.TimerFired(Sender: TObject);
begin
  FilterNow;
end;

end.
