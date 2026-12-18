/// <summary>Rahmen der Knoten „Base“ und je Modul unter Tools › Optionen › Atlas › Module, gebaut erst beim
/// Zeigen.</summary>
/// <remarks>
/// Rahmen der Knoten „Base“ und je Modul unter Tools › Optionen › Atlas › Module (#3502):
/// - Die IDE legt beim Öffnen des Dialogs den Frame jedes Knotens an und ruft FrameCreated, auch für Knoten, die
///   niemand ansieht. Jeder Knoten baute dabei die ganze Atlas-Seite (alle Bereiche, alle Abschnitte der Module)
///   und blendete nur aus, was nicht zu ihm gehört: mit Base und 14 Modulen 15 volle Seiten, zusammen über 5 s im
///   Hauptthread, ehe der Dialog erschien.
/// - Der Rahmen selbst ist leer. OnBuild läuft einmal, sobald er zum ersten Mal sichtbar wird (bzw. sofort, wenn er
///   es beim Setzen schon ist); der Aufrufer legt dann die Seite an und hängt sie mit Attach ein. Ein Knoten, den
///   niemand öffnet, kostet so nur den leeren Rahmen.
/// - Erstes Zeigen über einen noch verborgenen Elternteil (die IDE blendet den Bereich der Seite nach dem Rahmen
///   ein): Die VCL zeigt in TWinControl.UpdateShowing erst die Kinder und setzt danach Showing des Elternteils.
///   Eine Seite, die der Rahmen in diesem Moment einhängt, bleibt unsichtbar (UpdateControlState bricht am noch
///   verborgenen Elternteil ab, und niemand geht die Kinder danach erneut durch): Die Seite zeigte nur die
///   Überschrift der IDE, erst nach einem Wechsel zu einem anderen Knoten und zurück den Inhalt. Ist die Kette der
///   Eltern noch nicht sichtbar, baut der Rahmen deshalb erst über eine an sich selbst gepostete Nachricht, wenn
///   die VCL das Zeigen abgeschlossen hat.
/// - Measure misst den Aufbau einer Optionsseite als Funktion „Einstellungen“ in den Plugin-Zeiten, mit dem Namen
///   der Seite als Aktion. Vorher lief FrameCreated ohne Messung, und ein Hänger beim Öffnen stand im Bericht ohne
///   Funktion.</remarks>
unit Atlas.IDE.Base.Settings.Hosting.NodeFrame;

interface

uses
  System.Classes,
  System.SysUtils,
  Winapi.Messages,
  Vcl.Controls,
  Vcl.Forms;

type
  TAtlasSettingsNodeFrame = class;

  /// <summary>Baut den Inhalt eines Rahmens; ruft dazu Attach.</summary>
  TAtlasSettingsNodeBuild = reference to procedure(AFrame: TAtlasSettingsNodeFrame);

  TAtlasSettingsNodeFrame = class(TFrame)
  private const
    /// <summary>Gepostete Nachricht an den eigenen Rahmen: nach dem Zeigen bauen.</summary>
    cWmBuild = WM_USER + 1;
  public const
    /// <summary>Vorsilbe der Aktion je Optionsseite für den Einfrier-Wächter (Protokollname, nicht übersetzt).
    /// </summary>
    cActivityPrefix = 'Options page: ';
    /// <summary>Anfangsgröße wie die Seite „Atlas“ (logische Pixel); die IDE passt die Breite an ihren Bereich an.
    /// </summary>
    cWidth = 480;
    cHeight = 440;
  private
    FOnBuild: TAtlasSettingsNodeBuild;
    FBuilt: Boolean;
    FContent: TControl;
    /// <summary>Schreibzugriff auf OnBuild; baut, falls der Rahmen schon zu sehen ist.</summary>
    procedure SetOnBuild(const AValue: TAtlasSettingsNodeBuild);
    /// <summary>Sichtbarkeit geändert: baut, sobald der Rahmen zu sehen ist.</summary>
    procedure CMShowingChanged(var AMessage: TMessage); message CM_SHOWINGCHANGED;
    /// <summary>Baut den Inhalt, wenn der Rahmen noch zu sehen ist.</summary>
    procedure WMBuild(var AMessage: TMessage); message cWmBuild;
    /// <summary>Rahmen und alle Eltern bis zum Formular sind sichtbar: Eingehängtes wird sofort gezeigt.</summary>
    function ParentsShowing: Boolean;
    /// <summary>Baut sofort, wenn die Eltern sichtbar sind, sonst nach dem Zeigen (cWmBuild).</summary>
    procedure BuildWhenShown;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Ruft OnBuild, falls noch nicht geschehen; ohne OnBuild nichts.</summary>
    procedure EnsureBuilt;
    /// <summary>AContent füllt den Rahmen (alClient).</summary>
    procedure Attach(AContent: TControl);
    /// <summary>Misst AProc als Aufbau der Optionsseite APage (Funktion Einstellungen, Aktion cActivityPrefix +
    /// APage); Exceptions meldet die Sicherung. False bei Fehler oder abgeschalteter Funktion.</summary>
    class function Measure(const APage: string; const AProc: TProc): Boolean; static;
    /// <summary>Läuft beim ersten Zeigen; ist der Rahmen beim Setzen schon sichtbar, sofort.</summary>
    property OnBuild: TAtlasSettingsNodeBuild read FOnBuild write SetOnBuild;
    /// <summary>OnBuild ist gelaufen.</summary>
    property Built: Boolean read FBuilt;
    /// <summary>Mit Attach eingehängter Inhalt; nil vorher.</summary>
    property Content: TControl read FContent;
  end;

implementation

{$R *.dfm}

uses
  Winapi.Windows,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.Hangs;

{ TAtlasSettingsNodeFrame }

constructor TAtlasSettingsNodeFrame.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  Width := ScaleValue(cWidth);
  Height := ScaleValue(cHeight);
  // Wie die Seite: Scrollt der Rahmen selbst, springt er beim Reiterwechsel der Seite zum Fokus.
  AutoScroll := False;
end;

procedure TAtlasSettingsNodeFrame.SetOnBuild(const AValue: TAtlasSettingsNodeBuild);
begin
  FOnBuild := AValue;
  BuildWhenShown;
end;

procedure TAtlasSettingsNodeFrame.CMShowingChanged(var AMessage: TMessage);
begin
  inherited;
  BuildWhenShown;
end;

procedure TAtlasSettingsNodeFrame.WMBuild(var AMessage: TMessage);
begin
  // Wieder verborgen, ehe die Nachricht kam: Das nächste Zeigen baut.
  if ParentsShowing then
  begin
    EnsureBuilt;
  end;
end;

function TAtlasSettingsNodeFrame.ParentsShowing: Boolean;
var
  mControl: TWinControl;
begin
  Result := Showing;
  mControl := Parent;
  while Result and (mControl <> nil) do
  begin
    Result := mControl.Showing;
    mControl := mControl.Parent;
  end;
end;

procedure TAtlasSettingsNodeFrame.BuildWhenShown;
begin
  if FBuilt or not Assigned(FOnBuild) or not Showing then
  begin
    Exit;
  end;
  if ParentsShowing then
  begin
    EnsureBuilt;
  end
  else
  begin
    // Showing ist gesetzt, also hat der Rahmen ein Fenster. Geht es vorher zu, verfällt die Nachricht.
    PostMessage(Handle, cWmBuild, 0, 0);
  end;
end;

procedure TAtlasSettingsNodeFrame.EnsureBuilt;
begin
  if FBuilt or not Assigned(FOnBuild) then
  begin
    Exit;
  end;
  FBuilt := True;
  FOnBuild(Self);
end;

procedure TAtlasSettingsNodeFrame.Attach(AContent: TControl);
begin
  FContent := AContent;
  AContent.Align := alClient;
  AContent.Parent := Self;
end;

class function TAtlasSettingsNodeFrame.Measure(const APage: string; const AProc: TProc): Boolean;
var
  mProc: TProc;
begin
  mProc := AProc;
  Result := TAtlasGuard.Run(TAtlasFeature.Settings,
    procedure
    var
      mActivity: IInterface;
    begin
      mActivity := TAtlasActivity.Scope(cActivityPrefix + APage);
      mProc();
    end);
end;

end.
