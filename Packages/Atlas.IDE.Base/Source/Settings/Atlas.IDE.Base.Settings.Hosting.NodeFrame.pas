unit Atlas.IDE.Base.Settings.Hosting.NodeFrame;

// Rahmen der Knoten „Base“ und je Modul unter Tools › Optionen › Atlas › Module (#3502):
// - Die IDE legt beim Öffnen des Dialogs den Frame jedes Knotens an und ruft FrameCreated, auch für Knoten, die
//   niemand ansieht. Jeder Knoten baute dabei die ganze Atlas-Seite (alle Bereiche, alle Abschnitte der Module)
//   und blendete nur aus, was nicht zu ihm gehört: mit Base und 14 Modulen 15 volle Seiten, zusammen über 5 s im
//   Hauptthread, ehe der Dialog erschien.
// - Der Rahmen selbst ist leer. OnBuild läuft einmal, sobald er zum ersten Mal sichtbar wird (bzw. sofort, wenn er
//   es beim Setzen schon ist); der Aufrufer legt dann die Seite an und hängt sie mit Attach ein. Ein Knoten, den
//   niemand öffnet, kostet so nur den leeren Rahmen.
// - Measure misst den Aufbau einer Optionsseite als Funktion „Einstellungen“ in den Plugin-Zeiten, mit dem Namen
//   der Seite als Aktion. Vorher lief FrameCreated ohne Messung, und ein Hänger beim Öffnen stand im Bericht ohne
//   Funktion.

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
    procedure SetOnBuild(const AValue: TAtlasSettingsNodeBuild);
    procedure CMShowingChanged(var AMessage: TMessage); message CM_SHOWINGCHANGED;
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
  if Showing then
  begin
    EnsureBuilt;
  end;
end;

procedure TAtlasSettingsNodeFrame.CMShowingChanged(var AMessage: TMessage);
begin
  inherited;
  if Showing then
  begin
    EnsureBuilt;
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
