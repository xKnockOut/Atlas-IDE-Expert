unit Atlas.IDE.VersionControl.Shell.SettingsPart;

// Bausteine der Seite „Versionsverwaltung“ im Optionsdialog (#1905):
// - TAtlasVcsSettingsPart: ein Teil der Seite (Art, Programme, Projekt, Projekte, Server, Branches). Die Bausteine
//   AddTitle, AddPanel, AddFieldRow … legen Zeilen über IAtlasSettingsSectionHost an; gebundene Felder lädt und
//   speichert Base, eigene Zeilen liest und schreibt der Teil über IAtlasSettingsValues.
// - TAtlasVcsSettingsOwner: Besitzer der eigenen Steuerelemente eines Abschnitts (freigegeben in Close) und Zugang
//   zu den anderen Teilen (Part<T>) und zur Seite (Host).

interface

uses
  System.Classes,
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ComCtrls,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.VersionControl.Shell.Texts,
  Atlas.IDE.Base.Foundation.SettingsSections,
  Atlas.Vcl.Options.ChoiceBox;

const
  cVcsButtonGap = 6;

type
  TAtlasVcsSettingsPart = class;

  TAtlasVcsSettingsOwner = class(TComponent)
  private
    FHost: IAtlasSettingsSectionHost;
    FParts: TList<TAtlasVcsSettingsPart>;
  public
    constructor CreateFor(const AHost: IAtlasSettingsSectionHost; AParts: TList<TAtlasVcsSettingsPart>);
    /// <summary>Teil der Klasse T; jeder Teil steht einmal im Abschnitt.</summary>
    function Part<T: TAtlasVcsSettingsPart>: T;
    /// <summary>Ein Wert in einer eigenen Zeile hat sich geändert: Punkte und Sperren neu.</summary>
    procedure RefreshMarks;
    property Host: IAtlasSettingsSectionHost read FHost;
  end;

  /// <summary>Teil der Seite Versionsverwaltung. Maße an den Bausteinen (Höhe, Breite, Lage) in logischen Pixeln
  /// (96 dpi); skaliert wird in den Bausteinen.</summary>
  TAtlasVcsSettingsPart = class
  protected const
    /// <summary>Höhe eines Hinweises mit zwei bzw. drei Zeilen.</summary>
    cNoteHeight = 36;
    cLongNoteHeight = 52;
    /// <summary>Feldzeile (AddFieldRow): Höhe, Oberkante der Beschriftung, linke Kante des Felds.</summary>
    cFieldRowHeight = 26;
    cFieldCaptionTop = 5;
    cFieldLeft = 90;
    /// <summary>Höhe einer Zeile mit Knöpfen oder Kästchen nebeneinander.</summary>
    cButtonRowHeight = 32;
    /// <summary>Höhe einer Zeile mit einem einzeiligen Hinweis unter einem Feld oder einer Liste.</summary>
    cStateRowHeight = 18;
    /// <summary>Oberkante eines Kästchens bzw. einer Beschriftung in einer Zeile ohne Eingabefeld.</summary>
    cCheckTop = 3;
  protected
    /// <summary>Besitzer der eigenen Steuerelemente; nil vor Build und nach Close.</summary>
    FPage: TAtlasVcsSettingsOwner;
    function Host: IAtlasSettingsSectionHost;
    procedure AddTitle(AId: TAtlasVcsShellTextId);
    /// <summary>Eigene Zeile; AKeys: Schlüssel, die der Teil darin selbst liest und schreibt.</summary>
    function AddPanel(AHeight: Integer): TWinControl; overload;
    function AddPanel(AHeight: Integer; const AKeys: TArray<string>): TWinControl; overload;
    function AddWrappedLabel(AHeight: Integer; const ACaption: string): TLabel;
    /// <summary>Umbrechender Hinweis in grauer Schrift des Stils.</summary>
    function AddNote(AHeight: Integer; const ACaption: string): TLabel;
    /// <summary>Zeile mit Beschriftung links und AControl daneben.</summary>
    function AddFieldRow(AId: TAtlasVcsShellTextId; AControl: TWinControl; AWidth: Integer): TWinControl; overload;
    function AddFieldRow(AId: TAtlasTextId; AControl: TWinControl; AWidth: Integer): TWinControl; overload;
    function AddFieldRowCaption(const ACaption: string; AControl: TWinControl; AWidth: Integer): TWinControl;
    function AddRowButton(AParent: TWinControl; ALeft, AWidth: Integer; AId: TAtlasVcsShellTextId;
      AClick: TNotifyEvent): TButton; overload;
    function AddRowButton(AParent: TWinControl; ALeft, AWidth: Integer; AId: TAtlasTextId;
      AClick: TNotifyEvent): TButton; overload;
    function AddRowButtonCaption(AParent: TWinControl; ALeft, AWidth: Integer; const ACaption: string;
      AClick: TNotifyEvent): TButton;
    class procedure AddListColumn(AList: TListView; AId: TAtlasVcsShellTextId; AWidth: Integer); overload; static;
    class procedure AddListColumn(AList: TListView; AId: TAtlasTextId; AWidth: Integer); overload; static;
    class procedure AddListColumnCaption(AList: TListView; const ACaption: string; AWidth: Integer); static;
    /// <summary>Auswahl an AKey, gespeichert als AValues in derselben Reihenfolge wie ACaptions.</summary>
    function AddChoice(
      const AKey: string; ACaption: TAtlasVcsShellTextId; const ACaptions: array of TAtlasVcsShellTextId;
      const AValues: TArray<string>): TAtlasChoiceBox;
    procedure Allow(AControl: TControl; AValue: Boolean);
    procedure Attach(ARow, AAnchor: TControl);
    function ListReady(AControl: TWinControl): Boolean;
  public
    /// <summary>Zeilen anlegen; FPage ist gesetzt.</summary>
    procedure Build; virtual;
    procedure Load(const AValues: IAtlasSettingsValues); virtual;
    procedure Save(const AValues: IAtlasSettingsValues); virtual;
    /// <summary>Die Seite hat ein Fenster: Listen füllen; alle Abschnitte sind gebaut.</summary>
    procedure WindowReady; virtual;
    /// <summary>Vor Build bzw. nach Close: Besitzer setzen bzw. lösen.</summary>
    procedure Attached(APage: TAtlasVcsSettingsOwner); virtual;
  end;

implementation

uses
  System.SysUtils,
  Vcl.Graphics,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Theme.Service;

const
  cRowButtonTop = 3;

{ TAtlasVcsSettingsOwner }

constructor TAtlasVcsSettingsOwner.CreateFor(const AHost: IAtlasSettingsSectionHost;
  AParts: TList<TAtlasVcsSettingsPart>);
begin
  inherited Create(nil);
  FHost := AHost;
  FParts := AParts;
end;

function TAtlasVcsSettingsOwner.Part<T>: T;
const
  cPartMissing = 'Teil %s fehlt im Abschnitt Versionsverwaltung'; // german-ok: Programmierfehler
var
  mPart: TAtlasVcsSettingsPart;
begin
  for mPart in FParts do
  begin
    if mPart is T then
    begin
      Exit(T(mPart));
    end;
  end;
  raise EArgumentException.CreateFmt(cPartMissing, [T.ClassName]);
end;

procedure TAtlasVcsSettingsOwner.RefreshMarks;
begin
  if FHost <> nil then
  begin
    FHost.Changed;
  end;
end;

{ TAtlasVcsSettingsPart }

function TAtlasVcsSettingsPart.Host: IAtlasSettingsSectionHost;
begin
  Result := FPage.Host;
end;

procedure TAtlasVcsSettingsPart.AddTitle(AId: TAtlasVcsShellTextId);
begin
  Host.AddTitle(TAtlasVcsShellTexts.Text(AId));
end;

function TAtlasVcsSettingsPart.AddPanel(AHeight: Integer): TWinControl;
begin
  Result := Host.AddRow(AHeight, nil) as TWinControl;
end;

function TAtlasVcsSettingsPart.AddPanel(AHeight: Integer; const AKeys: TArray<string>): TWinControl;
begin
  Result := Host.AddRow(AHeight, AKeys) as TWinControl;
end;

function TAtlasVcsSettingsPart.AddWrappedLabel(AHeight: Integer; const ACaption: string): TLabel;
begin
  Result := Host.AddHint(ACaption, AHeight) as TLabel;
end;

function TAtlasVcsSettingsPart.AddNote(AHeight: Integer; const ACaption: string): TLabel;
begin
  Result := AddWrappedLabel(AHeight, ACaption);
  TAtlasUiTheme.UseFontColor(Result, clGrayText);
end;

function TAtlasVcsSettingsPart.AddFieldRow(
  AId: TAtlasVcsShellTextId; AControl: TWinControl; AWidth: Integer): TWinControl;
begin
  Result := AddFieldRowCaption(TAtlasVcsShellTexts.Text(AId), AControl, AWidth);
end;

function TAtlasVcsSettingsPart.AddFieldRow(AId: TAtlasTextId; AControl: TWinControl; AWidth: Integer): TWinControl;
begin
  Result := AddFieldRowCaption(TAtlasStrings.Text(AId), AControl, AWidth);
end;

function TAtlasVcsSettingsPart.AddFieldRowCaption(const ACaption: string; AControl: TWinControl;
  AWidth: Integer): TWinControl;
var
  mCaption: TLabel;
begin
  Result := AddPanel(cFieldRowHeight);
  mCaption := TLabel.Create(FPage);
  mCaption.Parent := Result;
  mCaption.Caption := ACaption + ':';
  mCaption.Left := 0;
  mCaption.Top := mCaption.ScaleValue(cFieldCaptionTop);
  AControl.Parent := Result;
  AControl.Left := AControl.ScaleValue(cFieldLeft);
  AControl.Top := 1;
  AControl.Width := AControl.ScaleValue(AWidth);
end;

function TAtlasVcsSettingsPart.AddRowButton(AParent: TWinControl; ALeft, AWidth: Integer; AId: TAtlasVcsShellTextId;
  AClick: TNotifyEvent): TButton;
begin
  Result := AddRowButtonCaption(AParent, ALeft, AWidth, TAtlasVcsShellTexts.Text(AId), AClick);
end;

function TAtlasVcsSettingsPart.AddRowButton(AParent: TWinControl; ALeft, AWidth: Integer; AId: TAtlasTextId;
  AClick: TNotifyEvent): TButton;
begin
  Result := AddRowButtonCaption(AParent, ALeft, AWidth, TAtlasStrings.Text(AId), AClick);
end;

function TAtlasVcsSettingsPart.AddRowButtonCaption(AParent: TWinControl; ALeft, AWidth: Integer;
  const ACaption: string; AClick: TNotifyEvent): TButton;
begin
  Result := TButton.Create(FPage);
  Result.Parent := AParent;
  Result.Caption := ACaption;
  Result.Left := Result.ScaleValue(ALeft);
  Result.Top := Result.ScaleValue(cRowButtonTop);
  Result.Width := Result.ScaleValue(AWidth);
  Result.OnClick := AClick;
end;

class procedure TAtlasVcsSettingsPart.AddListColumn(AList: TListView; AId: TAtlasVcsShellTextId; AWidth: Integer);
begin
  AddListColumnCaption(AList, TAtlasVcsShellTexts.Text(AId), AWidth);
end;

class procedure TAtlasVcsSettingsPart.AddListColumn(AList: TListView; AId: TAtlasTextId; AWidth: Integer);
begin
  AddListColumnCaption(AList, TAtlasStrings.Text(AId), AWidth);
end;

class procedure TAtlasVcsSettingsPart.AddListColumnCaption(AList: TListView; const ACaption: string;
  AWidth: Integer);
begin
  TAtlasListView.AddColumnTo(AList, ACaption, AWidth);
end;

function TAtlasVcsSettingsPart.AddChoice(const AKey: string; ACaption: TAtlasVcsShellTextId;
  const ACaptions: array of TAtlasVcsShellTextId; const AValues: TArray<string>): TAtlasChoiceBox;
var
  mCaptions: TArray<string>;
  mIndex: Integer;
begin
  SetLength(mCaptions, Length(ACaptions));
  for mIndex := 0 to High(ACaptions) do
  begin
    mCaptions[mIndex] := TAtlasVcsShellTexts.Text(ACaptions[mIndex]);
  end;
  Result := Host.AddChoice(AKey, TAtlasVcsShellTexts.Text(ACaption), mCaptions, AValues) as TAtlasChoiceBox;
end;

procedure TAtlasVcsSettingsPart.Allow(AControl: TControl; AValue: Boolean);
begin
  if (FPage <> nil) and (AControl <> nil) then
  begin
    Host.Allow(AControl, AValue);
  end;
end;

procedure TAtlasVcsSettingsPart.Attach(ARow, AAnchor: TControl);
begin
  Host.Attach(ARow, AAnchor);
end;

function TAtlasVcsSettingsPart.ListReady(AControl: TWinControl): Boolean;
begin
  Result := (FPage <> nil) and Host.ListReady(AControl);
end;

procedure TAtlasVcsSettingsPart.Build;
begin
  // Ohne eigene Zeilen.
end;

procedure TAtlasVcsSettingsPart.Load(const AValues: IAtlasSettingsValues);
begin
  // Gebundene Felder lädt die Seite selbst.
end;

procedure TAtlasVcsSettingsPart.Save(const AValues: IAtlasSettingsValues);
begin
  // Gebundene Felder speichert die Seite selbst.
end;

procedure TAtlasVcsSettingsPart.WindowReady;
begin
  // Ohne Listen.
end;

procedure TAtlasVcsSettingsPart.Attached(APage: TAtlasVcsSettingsOwner);
begin
  FPage := APage;
end;

end.
