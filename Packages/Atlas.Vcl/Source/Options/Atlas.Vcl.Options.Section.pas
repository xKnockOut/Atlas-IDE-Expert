/// <summary>Grundklasse für Abschnitte der Optionsseite „Atlas“ mit leeren Vorgaben und typisierten
/// Bausteinen.</summary>
/// <remarks>
/// TAtlasOptionsSection reicht die Bausteine der Seite (IAtlasSettingsSectionHost) typisiert weiter: Schalter, Zahl,
/// Text, Tastenkürzel, Auswahl, eigene Elemente. Ein Feature leitet in seinem Hosting je Reiter eine Klasse ab,
/// überschreibt AreaId und BuildRows und, wenn es eigene Elemente hat, Load und Save. Die Klasse kennt Base nicht; als
/// Abschnitt eines Moduls meldet sie die Composition mit TAtlasSettingsSectionAdapter (Atlas.IDE.Base.Core.
/// SettingsSection) an. Die Elemente gehören der Seite; nach Close greift der Abschnitt nicht mehr auf sie zu.
/// </remarks>
unit Atlas.Vcl.Options.Section;

interface

uses
  Vcl.StdCtrls,
  Atlas.Plugin.Settings.Contract.SectionHost,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.Vcl.Options.ChoiceBox;

type
  /// <summary>Abschnitt einer Optionsseite. Gezählt (TInterfacedObject), damit ihn auch Rückrufe als Interface halten
  /// dürfen.</summary>
  TAtlasOptionsSection = class(TInterfacedObject)
  private
    FHost: IAtlasSettingsSectionHost;
    FClosed: Boolean;
  protected
    /// <summary>Elemente des Abschnitts über die Bausteine unten anlegen; Host ist gesetzt.</summary>
    procedure BuildRows; virtual; abstract;
    /// <summary>Zwischenüberschrift ACaption.</summary>
    procedure Title(const ACaption: string);
    /// <summary>Schalter für die Einstellung AKey mit Beschriftung ACaption.</summary>
    function Switch(const AKey, ACaption: string): TCheckBox;
    /// <summary>Schalter des Moduls mit der Beschriftung aus dem Katalog.</summary>
    function ModuleSwitch(const AKey: string): TCheckBox;
    /// <summary>Zahlenfeld für die Einstellung AKey.</summary>
    function Number(const AKey, ACaption: string): TEdit;
    /// <summary>Textfeld für die Einstellung AKey.</summary>
    function Line(const AKey, ACaption: string): TEdit;
    /// <summary>Feld für ein Tastenkürzel der Einstellung AKey.</summary>
    function Key(const AKey, ACaption: string): TEdit;
    /// <summary>Auswahl für die Einstellung AKey mit den Texten ACaptions und den Werten AValues.</summary>
    function Choice(const AKey, ACaption: string; const ACaptions, AValues: TArray<string>): TAtlasChoiceBox;
    /// <summary>Haken, den der Abschnitt selbst liest und schreibt; nach AKeys richten sich Punkt, Zurücksetzen und
    /// Sperre.</summary>
    function OwnCheck(const ACaption: string; const AKeys: TArray<string>): TCheckBox;
    /// <summary>Zahlenfeld, das der Abschnitt selbst liest und schreibt; AKeys wie bei OwnCheck.</summary>
    function OwnNumber(const ACaption: string; const AKeys: TArray<string>): TEdit;
    /// <summary>Textfeld, das der Abschnitt selbst liest und schreibt; AKeys wie bei OwnCheck.</summary>
    function OwnText(const ACaption: string; const AKeys: TArray<string>): TEdit;
    /// <summary>Auswahl, die der Abschnitt selbst liest und schreibt; ACaptions sind die Texte, AKeys wie bei
    /// OwnCheck.</summary>
    function OwnChoice(const ACaption: string; const ACaptions, AKeys: TArray<string>): TAtlasChoiceBox;
    /// <summary>Gastgeber der Seite, gesetzt ab Build.</summary>
    property Host: IAtlasSettingsSectionHost read FHost;
  public
    /// <summary>Abschnitt ohne Gastgeber.</summary>
    constructor Create; virtual;
    /// <summary>Reiter der Optionsseite: Seite (x-page, z. B. „Compiler“) oder Bereich (x-area, z. B. „issues“).
    /// </summary>
    function AreaId: string; virtual; abstract;
    /// <summary>Legt die Zeilen einmal über AHost an; nach Close nicht mehr.</summary>
    procedure Build(const AHost: IAtlasSettingsSectionHost);
    /// <summary>Werte der eigenen Elemente aus AValues zeigen (gebundene Felder lädt die Seite selbst).</summary>
    procedure Load(const AValues: IAtlasSettingsValues); virtual;
    /// <summary>Werte der eigenen Elemente nach AValues schreiben.</summary>
    procedure Save(const AValues: IAtlasSettingsValues); virtual;
    /// <summary>Die Seite hat jetzt ein Fenster: Listen füllen, die ListReady vorher abgelehnt hat.</summary>
    procedure WindowReady; virtual;
    /// <summary>„Einstellung zeigen“ mit Vorgabe: AKey ist die Einstellung, AArgument die Vorgabe. False, wenn AKey
    /// nicht zum Abschnitt gehört.</summary>
    function Show(const AKey, AArgument: string): Boolean; virtual;
    /// <summary>Die Seite schließt oder das Modul geht: eigene Steuerelemente und Ereignisse lösen.</summary>
    procedure Close; virtual;
    /// <summary>True nach Close; danach baut der Abschnitt nichts mehr.</summary>
    property Closed: Boolean read FClosed;
  end;

  TAtlasOptionsSectionClass = class of TAtlasOptionsSection;

implementation

{ TAtlasOptionsSection }

constructor TAtlasOptionsSection.Create;
begin
  inherited Create;
end;

procedure TAtlasOptionsSection.Title(const ACaption: string);
begin
  FHost.AddTitle(ACaption);
end;

function TAtlasOptionsSection.Switch(const AKey, ACaption: string): TCheckBox;
begin
  Result := FHost.AddSwitch(AKey, ACaption) as TCheckBox;
end;

function TAtlasOptionsSection.ModuleSwitch(const AKey: string): TCheckBox;
begin
  Result := FHost.AddModuleSwitch(AKey) as TCheckBox;
end;

function TAtlasOptionsSection.Number(const AKey, ACaption: string): TEdit;
begin
  Result := FHost.AddNumber(AKey, ACaption) as TEdit;
end;

function TAtlasOptionsSection.Line(const AKey, ACaption: string): TEdit;
begin
  Result := FHost.AddText(AKey, ACaption) as TEdit;
end;

function TAtlasOptionsSection.Key(const AKey, ACaption: string): TEdit;
begin
  Result := FHost.AddKey(AKey, ACaption) as TEdit;
end;

function TAtlasOptionsSection.Choice(const AKey, ACaption: string;
  const ACaptions, AValues: TArray<string>): TAtlasChoiceBox;
begin
  Result := FHost.AddChoice(AKey, ACaption, ACaptions, AValues) as TAtlasChoiceBox;
end;

function TAtlasOptionsSection.OwnCheck(const ACaption: string; const AKeys: TArray<string>): TCheckBox;
begin
  Result := FHost.AddOwnCheck(ACaption, AKeys) as TCheckBox;
end;

function TAtlasOptionsSection.OwnNumber(const ACaption: string; const AKeys: TArray<string>): TEdit;
begin
  Result := FHost.AddOwnNumber(ACaption, AKeys) as TEdit;
end;

function TAtlasOptionsSection.OwnText(const ACaption: string; const AKeys: TArray<string>): TEdit;
begin
  Result := FHost.AddOwnText(ACaption, AKeys) as TEdit;
end;

function TAtlasOptionsSection.OwnChoice(const ACaption: string;
  const ACaptions, AKeys: TArray<string>): TAtlasChoiceBox;
begin
  Result := FHost.AddOwnChoice(ACaption, ACaptions, AKeys) as TAtlasChoiceBox;
end;

procedure TAtlasOptionsSection.Build(const AHost: IAtlasSettingsSectionHost);
begin
  if FClosed or (FHost <> nil) then
  begin
    Exit;
  end;
  FHost := AHost;
  BuildRows;
end;

procedure TAtlasOptionsSection.Load(const AValues: IAtlasSettingsValues);
begin
  // Ohne eigene Elemente: Die Seite lädt die gebundenen selbst.
end;

procedure TAtlasOptionsSection.Save(const AValues: IAtlasSettingsValues);
begin
  // Ohne eigene Elemente: Die Seite speichert die gebundenen selbst.
end;

procedure TAtlasOptionsSection.WindowReady;
begin
  // Ohne Listen, die ein Fenster brauchen.
end;

function TAtlasOptionsSection.Show(const AKey, AArgument: string): Boolean;
begin
  // Keine Einstellung mit Vorgabe.
  Result := False;
end;

procedure TAtlasOptionsSection.Close;
begin
  FClosed := True;
  FHost := nil;
end;

end.
