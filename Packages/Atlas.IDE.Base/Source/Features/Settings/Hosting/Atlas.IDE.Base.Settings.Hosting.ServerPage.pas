/// <summary>Seite „Atlas › Server“ unter Tools › Optionen: Einstellungsdateien bearbeiten und Index-Cache
/// löschen.</summary>
/// <remarks>
/// Seite „Atlas › Server“ unter Tools › Optionen › Drittanbieter (#227):
///   - Weitere Einstellungen des Servers für alle Projekte (%APPDATA%\Atlas\settings.json,
///     ohne die Werte der übrigen Reiter) und die des aktiven Projekts (atlas.json)
///     im Dialog bearbeiten; jede Einstellung hat genau einen Ort (#227).
///   - „Index-Cache löschen“ (#184).
/// Baseline (#97) und Unterdrückungen je Regel (#147) stehen auf der Seite
/// Prüfregeln im Abschnitt des Moduls Prüfregeln (#1755).
/// Reine VCL; die Seite kennt weder Server noch Dateien. Die IDE-Schicht liefert
/// Texte und führt die Aktionen aus (AtlasServer.exe als Prozess bzw. Dialog).</remarks>
unit Atlas.IDE.Base.Settings.Hosting.ServerPage;

interface

uses
  System.SysUtils,
  System.Classes,
  System.UITypes,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Forms;

type
  /// <summary>Was die IDE-Schicht für die Seite liefert; nicht gesetzte Haken lassen ihren Knopf aus.</summary>
  TAtlasServerPageHooks = record
    EditGlobal: TProc;
    EditProject: TProc;
    ClearCache: TFunc<string>;
    Confirm: TFunc<string, Boolean>;
  end;

  TAtlasServerPage = class(TFrame)
  private
    FNextTop: Integer;
    FEditGlobal: TButton;
    FEditProject: TButton;
    FCacheInfo: TLabel;
    FCacheClear: TButton;
    FHooks: TAtlasServerPageHooks;
    /// <summary>Zeile der Höhe AHeight in logischen Pixeln (96 dpi).</summary>
    function AddPanel(AHeight: Integer): TPanel;
    /// <summary>Neue Überschrift ACaption.</summary>
    function AddTitle(const ACaption: string): TLabel;
    /// <summary>Knopf in APanel an ALeft (logische Pixel, 96 dpi).</summary>
    function AddButton(APanel: TPanel; const ACaption: string; ALeft: Integer; AClick: TNotifyEvent): TButton;
    /// <summary>Knopf: globale Einstellungen bearbeiten.</summary>
    procedure EditGlobalClick(Sender: TObject);
    /// <summary>Knopf: Projekt-Einstellungen bearbeiten.</summary>
    procedure EditProjectClick(Sender: TObject);
    /// <summary>Knopf: Index-Cache nach Rückfrage löschen.</summary>
    procedure CacheClearClick(Sender: TObject);
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Knöpfe nach den gesetzten Ereignissen freigeben.</summary>
    procedure Reload;
    /// <summary>Knopf für die globalen Einstellungen.</summary>
    property EditGlobal: TButton read FEditGlobal;
    /// <summary>Stand des Index-Cache.</summary>
    property CacheInfo: TLabel read FCacheInfo;
    /// <summary>Knopf zum Löschen des Index-Cache.</summary>
    property CacheClear: TButton read FCacheClear;
    /// <summary>Bearbeitet die globalen Einstellungen.</summary>
    property OnEditGlobal: TProc read FHooks.EditGlobal write FHooks.EditGlobal;
    /// <summary>Bearbeitet die Projekt-Einstellungen.</summary>
    property OnEditProject: TProc read FHooks.EditProject write FHooks.EditProject;
    /// <summary>Index-Cache leeren; Ergebnis als Meldung unter dem Abschnitt.</summary>
    property OnClearCache: TFunc<string> read FHooks.ClearCache write FHooks.ClearCache;
    /// <summary>Rückfrage vor dem Löschen; Standard: Dialog mit Ja/Nein.</summary>
    property Confirm: TFunc<string, Boolean> read FHooks.Confirm write FHooks.Confirm;
  end;

implementation

uses
  Atlas.Vcl.Forms.Dialog,
  Atlas.IDE.Base.Settings.Hosting.Texts,
  Atlas.IDE.Base.Settings.Hosting.Page.Sheets,
  Atlas.Vcl.Theme.Service;

const
  // Linker Rand des Knopfs für die Projekteinstellungen.
  cEditProjectLeft = 230;
  /// <summary>Anfangsgröße der Seite (logische Pixel); die IDE passt sie an ihren Bereich an.</summary>
  cPageWidth = 480;
  cPageHeight = 520;
  /// <summary>Zeile mit Knöpfen: Höhe, Oberkante und Breite der Knöpfe.</summary>
  cButtonRowHeight = 32;
  cButtonTop = 3;
  cButtonWidth = 220;
  /// <summary>Überschrift: Höhe und Oberkante des Textes.</summary>
  cTitleHeight = 22;
  cTitleTop = 4;
  /// <summary>Graue Zeile zum Cache: Höhe und Oberkante des Textes.</summary>
  cInfoHeight = 20;
  cInfoTop = 2;

{$R *.dfm}

{ TAtlasServerPage }

constructor TAtlasServerPage.Create(AOwner: TComponent);
var
  mPanel: TPanel;
begin
  inherited Create(AOwner);
  Name := 'AtlasServerPage';
  Width := ScaleValue(cPageWidth);
  Height := ScaleValue(cPageHeight);
  FNextTop := 100;
  AddTitle(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.ServerPageGlobalTitle));
  mPanel := AddPanel(cButtonRowHeight);
  FEditGlobal := AddButton(mPanel, TAtlasSettingsStrings.Text(TAtlasSettingsTextId.ServerPageGlobalEdit), 0,
    EditGlobalClick);
  FEditProject := AddButton(mPanel, TAtlasSettingsStrings.Text(TAtlasSettingsTextId.ServerPageProjectEdit),
    cEditProjectLeft,
    EditProjectClick);

  AddTitle(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.ServerPageCacheTitle));
  mPanel := AddPanel(cButtonRowHeight);
  FCacheClear := AddButton(mPanel, TAtlasSettingsStrings.Text(TAtlasSettingsTextId.ServerPageCacheClear), 0,
    CacheClearClick);
  mPanel := AddPanel(cInfoHeight);
  FCacheInfo := TLabel.Create(Self);
  FCacheInfo.Parent := mPanel;
  FCacheInfo.Left := 0;
  FCacheInfo.Top := FCacheInfo.ScaleValue(cInfoTop);
  TAtlasUiTheme.UseFontColor(FCacheInfo, clGrayText);
  Reload;
end;

function TAtlasServerPage.AddPanel(AHeight: Integer): TPanel;
begin
  Result := TAtlasSettingsPageSheets.NewTopPanel(Self, AHeight, FNextTop);
end;

function TAtlasServerPage.AddTitle(const ACaption: string): TLabel;
var
  mPanel: TPanel;
begin
  mPanel := AddPanel(cTitleHeight);
  Result := TLabel.Create(Self);
  Result.Parent := mPanel;
  Result.Caption := ACaption;
  Result.Font.Style := [fsBold];
  Result.Left := 0;
  Result.Top := Result.ScaleValue(cTitleTop);
end;

function TAtlasServerPage.AddButton(APanel: TPanel; const ACaption: string; ALeft: Integer;
  AClick: TNotifyEvent): TButton;
begin
  Result := TButton.Create(Self);
  Result.Parent := APanel;
  Result.Caption := ACaption;
  // ALeft in logischen Pixeln wie die Breite.
  Result.Left := Result.ScaleValue(ALeft);
  Result.Top := Result.ScaleValue(cButtonTop);
  Result.Width := Result.ScaleValue(cButtonWidth);
  Result.OnClick := AClick;
end;

procedure TAtlasServerPage.EditGlobalClick(Sender: TObject);
begin
  if Assigned(FHooks.EditGlobal) then
  begin
    FHooks.EditGlobal();
  end;
end;

procedure TAtlasServerPage.EditProjectClick(Sender: TObject);
begin
  if Assigned(FHooks.EditProject) then
  begin
    FHooks.EditProject();
  end;
end;

procedure TAtlasServerPage.CacheClearClick(Sender: TObject);
begin
  if Assigned(FHooks.ClearCache) and
    TAtlasDialog.Confirmed(FHooks.Confirm, TAtlasSettingsStrings.Text(TAtlasSettingsTextId.ServerPageCacheConfirm)) then
  begin
    FCacheInfo.Caption := FHooks.ClearCache();
  end;
end;

procedure TAtlasServerPage.Reload;
begin
  FEditGlobal.Enabled := Assigned(FHooks.EditGlobal);
  FEditProject.Enabled := Assigned(FHooks.EditProject);
  FCacheClear.Enabled := Assigned(FHooks.ClearCache);
end;

end.
