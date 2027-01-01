/// <summary>Prüfbank für die Teile der Einstellungsseite „Issue-Tracker“ auf einer einfachen Seite.</summary>
/// <remarks>
/// Die Seite selbst prüft Atlas.IDE.Tracker.Issues.Hosting.SettingsSection.Tests an der echten Optionsseite.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.SettingsRows.TestSupport;

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Atlas.Plugin.Settings.Contract.SectionHost,
  Atlas.IDE.Tracker.Issues.Hosting.SettingsRows,
  Atlas.IDE.Tracker.Issues.Contract.SettingsTables;

type
  /// <summary>Seite aus Panels auf einem Formular; ohne Schlüssel, Punkte und Sperren.</summary>
  TPanelHost = class(TInterfacedObject, IAtlasSettingsSectionHost)
  private
    /// <summary>Formular der Zeilen.</summary>
    FForm: TForm;
    /// <summary>AControl als neue Zeile auf das Formular.</summary>
    function Added(AControl: TWinControl): TComponent;
  public
    /// <summary>Zeilen auf AForm.</summary>
    constructor Create(AForm: TForm);
    { IAtlasSettingsSectionHost }
    /// <inheritdoc/>
    procedure AddTitle(const ACaption: string);
    /// <inheritdoc/>
    function AddHint(const AText: string; AHeight: Integer): TComponent;
    /// <inheritdoc/>
    function AddSwitch(const AKey, ACaption: string): TComponent;
    /// <inheritdoc/>
    function AddModuleSwitch(const AKey: string): TComponent;
    /// <inheritdoc/>
    function AddNumber(const AKey, ACaption: string): TComponent;
    /// <inheritdoc/>
    function AddText(const AKey, ACaption: string): TComponent;
    /// <inheritdoc/>
    function AddChoice(const AKey, ACaption: string; const ACaptions, AValues: TArray<string>): TComponent;
    /// <inheritdoc/>
    function AddKey(const AKey, ACaption: string): TComponent;
    /// <inheritdoc/>
    function AddOwnCheck(const ACaption: string; const AKeys: TArray<string>): TComponent;
    /// <inheritdoc/>
    function AddOwnNumber(const ACaption: string; const AKeys: TArray<string>): TComponent;
    /// <inheritdoc/>
    function AddOwnText(const ACaption: string; const AKeys: TArray<string>): TComponent;
    /// <inheritdoc/>
    function AddOwnChoice(const ACaption: string; const ACaptions, AKeys: TArray<string>): TComponent;
    /// <inheritdoc/>
    procedure ShareKeys(AControl: TComponent; const AKeys: TArray<string>);
    /// <inheritdoc/>
    function AddRow(AHeight: Integer; const AKeys: TArray<string>): TComponent;
    /// <inheritdoc/>
    procedure Attach(ARow, AAnchor: TComponent);
    /// <inheritdoc/>
    procedure Changed;
    /// <inheritdoc/>
    procedure Allow(AControl: TComponent; AEnabled: Boolean);
    /// <inheritdoc/>
    function ListReady(AControl: TComponent): Boolean;
    /// <inheritdoc/>
    function Reveal(const AKey: string): Boolean;
    /// <inheritdoc/>
    function Shows(const AKey: string): Boolean;
  end;

  /// <summary>Formular mit Zeilen, Haken und Tabellen: zwei Verbindungen (Firma bei YouTrack, GitHub), je eine
  /// Abfrage dazu, ein Projekt und ein Textbaustein. Der geprüfte Teil muss vor der Prüfbank gehen.</summary>
  TTrackerSettingsBench = class
  private
    /// <summary>Formular der Seite.</summary>
    FForm: TForm;
    /// <summary>Tabellen der Seite.</summary>
    FTables: IAtlasTrackerSettingsTables;
    /// <summary>Haken der Seite.</summary>
    FHooks: TAtlasTrackerSettingsHooks;
    /// <summary>Zeilen der Seite.</summary>
    FRows: TAtlasTrackerSettingsRows;
  public
    /// <summary>Seite mit geladenen Tabellen und ohne Haken.</summary>
    constructor Create;
    /// <summary>Gibt Zeilen, Haken, Tabellen und Formular frei.</summary>
    destructor Destroy; override;
    /// <summary>Tabellen der Seite.</summary>
    property Tables: IAtlasTrackerSettingsTables read FTables;
    /// <summary>Haken der Seite.</summary>
    property Hooks: TAtlasTrackerSettingsHooks read FHooks;
    /// <summary>Zeilen der Seite.</summary>
    property Rows: TAtlasTrackerSettingsRows read FRows;
  end;

implementation

uses
  Vcl.StdCtrls,
  Atlas.Vcl.Options.ChoiceBox,
  Atlas.IDE.Tracker.Issues.Contract.SettingsPlan,
  Atlas.IDE.Tracker.Issues.Contract.SettingsTexts,
  Atlas.IDE.Tracker.Issues.Providers.SettingsPlan,
  Atlas.IDE.Tracker.Issues.Providers.SettingsTables,
  Atlas.IDE.Tracker.Issues.Providers.SettingsTexts;

/// <summary>Gespeicherter Text der Prüfbank zum Schlüssel AKey; ohne Tabelle leer.</summary>
function StoredText(const AKey: string): string;
begin
  Result := '';
  if AKey = TAtlasTrackerSettingsKeys.cConnectionsKey then
  begin
    Result := '[{"name": "Firma", "provider": "youtrack", "url": "https://yt.local"},' +
      ' {"name": "GitHub", "provider": "github", "url": "https://github.com"}]';
  end
  else if AKey = TAtlasTrackerSettingsKeys.cQueriesKey then
  begin
    Result := '[{"name": "A", "query": "#Offen", "connection": "Firma", "project": "ATL"},' +
      ' {"name": "B", "query": "state: op", "connection": "GitHub", "project": "a/b"}]';
  end
  else if AKey = TAtlasTrackerSettingsKeys.cProjectsKey then
  begin
    Result := '[{"match": "C:\\Kasse\\Kasse.dproj", "connection": "Firma", "project": "KAS"}]';
  end
  else if AKey = TAtlasTrackerSettingsKeys.cSnippetsKey then
  begin
    Result := '[{"name": "Dank", "text": "Danke!"}]';
  end;
end;

{ TPanelHost }

constructor TPanelHost.Create(AForm: TForm);
begin
  inherited Create;
  FForm := AForm;
end;

function TPanelHost.Added(AControl: TWinControl): TComponent;
begin
  AControl.Parent := FForm;
  Result := AControl;
end;

procedure TPanelHost.AddTitle(const ACaption: string);
begin
  Added(TPanel.Create(FForm));
end;

function TPanelHost.AddHint(const AText: string; AHeight: Integer): TComponent;
begin
  Result := Added(TPanel.Create(FForm));
end;

function TPanelHost.AddSwitch(const AKey, ACaption: string): TComponent;
begin
  Result := Added(TCheckBox.Create(FForm));
end;

function TPanelHost.AddModuleSwitch(const AKey: string): TComponent;
begin
  Result := Added(TCheckBox.Create(FForm));
end;

function TPanelHost.AddNumber(const AKey, ACaption: string): TComponent;
begin
  Result := Added(TEdit.Create(FForm));
end;

function TPanelHost.AddText(const AKey, ACaption: string): TComponent;
begin
  Result := Added(TEdit.Create(FForm));
end;

function TPanelHost.AddChoice(const AKey, ACaption: string; const ACaptions, AValues: TArray<string>): TComponent;
begin
  Result := Added(TAtlasChoiceBox.Create(FForm));
end;

function TPanelHost.AddKey(const AKey, ACaption: string): TComponent;
begin
  Result := Added(TEdit.Create(FForm));
end;

function TPanelHost.AddOwnCheck(const ACaption: string; const AKeys: TArray<string>): TComponent;
begin
  Result := Added(TCheckBox.Create(FForm));
end;

function TPanelHost.AddOwnNumber(const ACaption: string; const AKeys: TArray<string>): TComponent;
begin
  Result := Added(TEdit.Create(FForm));
end;

function TPanelHost.AddOwnText(const ACaption: string; const AKeys: TArray<string>): TComponent;
begin
  Result := Added(TEdit.Create(FForm));
end;

function TPanelHost.AddOwnChoice(const ACaption: string; const ACaptions, AKeys: TArray<string>): TComponent;
begin
  Result := Added(TAtlasChoiceBox.Create(FForm));
end;

procedure TPanelHost.ShareKeys(AControl: TComponent; const AKeys: TArray<string>);
begin
  // Ohne Punkte und Zurücksetzen gibt es nichts zu teilen.
end;

function TPanelHost.AddRow(AHeight: Integer; const AKeys: TArray<string>): TComponent;
begin
  Result := Added(TPanel.Create(FForm));
end;

procedure TPanelHost.Attach(ARow, AAnchor: TComponent);
begin
  // Ein Formular ohne Unterpunkte: Jede Zeile steht, wo sie angelegt wurde.
end;

procedure TPanelHost.Changed;
begin
  // Ohne Punkte und Sperren gibt es nichts nachzuziehen.
end;

procedure TPanelHost.Allow(AControl: TComponent; AEnabled: Boolean);
begin
  (AControl as TControl).Enabled := AEnabled;
end;

function TPanelHost.ListReady(AControl: TComponent): Boolean;
begin
  Result := False;
end;

function TPanelHost.Reveal(const AKey: string): Boolean;
begin
  Result := False;
end;

function TPanelHost.Shows(const AKey: string): Boolean;
begin
  Result := False;
end;

{ TTrackerSettingsBench }

constructor TTrackerSettingsBench.Create;
begin
  inherited Create;
  FForm := TForm.CreateNew(nil);
  FTables := TAtlasTrackerSettingsTables.Create;
  FTables.Load(
    function(const AKey: string): string
    begin
      Result := StoredText(AKey);
    end);
  FTables.ShareNames;
  FHooks := TAtlasTrackerSettingsHooks.Create(TAtlasTrackerSettingsTexts.Create as IAtlasTrackerSettingsTexts,
    TAtlasTrackerSettingsPlan.Create as IAtlasTrackerSettingsPlan);
  FRows := TAtlasTrackerSettingsRows.Create(TPanelHost.Create(FForm) as IAtlasSettingsSectionHost);
end;

destructor TTrackerSettingsBench.Destroy;
begin
  FRows.Free;
  FHooks.Free;
  FTables := nil;
  FForm.Free;
  inherited Destroy;
end;

end.
