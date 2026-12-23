unit Atlas.Tests.SettingsSectionHost;

// Optionsseite für Tests eines Abschnitts (IAtlasSettingsSectionHost): Zeilen auf einem Formular ohne Reiter und
// Bindungen. Laden und Speichern ruft der Test selbst, die Ablage steht in Atlas.Tests.SettingsValues. Ob Listen
// gefüllt werden dürfen, bestimmt Ready; Changes zählt die Meldungen des Abschnitts.

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Atlas.IDE.Base.Foundation.SettingsSections;

type
  /// <summary>Bausteine der Optionsseite auf einem Formular.</summary>
  TFakeSettingsSectionHost = class(TInterfacedObject, IAtlasSettingsSectionHost)
  private
    FForm: TForm;
    FReady: Boolean;
    FChanges: Integer;
    /// <summary>Zeile der Höhe AHeight unter den vorhandenen.</summary>
    function NewRow(AHeight: Integer): TWinControl;
  public
    /// <summary>Seite auf AForm; das Formular gehört dem Test und überlebt den Abschnitt.</summary>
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
    /// <summary>Hat die Seite schon ein Fenster?</summary>
    property Ready: Boolean read FReady write FReady;
    /// <summary>So oft kam Changed.</summary>
    property Changes: Integer read FChanges;
  end;

implementation

uses
  System.SysUtils,
  Vcl.StdCtrls,
  Atlas.Vcl.Options.ChoiceBox;

const
  cRowHeight = 26;

{ TFakeSettingsSectionHost }

constructor TFakeSettingsSectionHost.Create(AForm: TForm);
begin
  inherited Create;
  FForm := AForm;
  FReady := True;
end;

function TFakeSettingsSectionHost.NewRow(AHeight: Integer): TWinControl;
begin
  Result := TWinControl.Create(FForm);
  Result.Top := FForm.ControlCount * 200;
  Result.Height := AHeight;
  Result.Align := alTop;
  Result.Parent := FForm;
end;

procedure TFakeSettingsSectionHost.AddTitle(const ACaption: string);
begin
  AddHint(ACaption, cRowHeight);
end;

function TFakeSettingsSectionHost.AddHint(const AText: string; AHeight: Integer): TComponent;
var
  mLabel: TLabel;
begin
  mLabel := TLabel.Create(FForm);
  mLabel.Caption := AText;
  mLabel.Parent := NewRow(AHeight);
  Result := mLabel;
end;

function TFakeSettingsSectionHost.AddSwitch(const AKey, ACaption: string): TComponent;
var
  mCheck: TCheckBox;
begin
  mCheck := TCheckBox.Create(FForm);
  mCheck.Caption := ACaption;
  mCheck.Parent := NewRow(cRowHeight);
  Result := mCheck;
end;

function TFakeSettingsSectionHost.AddModuleSwitch(const AKey: string): TComponent;
begin
  Result := AddSwitch(AKey, AKey);
end;

function TFakeSettingsSectionHost.AddNumber(const AKey, ACaption: string): TComponent;
begin
  Result := AddText(AKey, ACaption);
end;

function TFakeSettingsSectionHost.AddText(const AKey, ACaption: string): TComponent;
var
  mEdit: TEdit;
begin
  mEdit := TEdit.Create(FForm);
  mEdit.Parent := NewRow(cRowHeight);
  Result := mEdit;
end;

function TFakeSettingsSectionHost.AddChoice(const AKey, ACaption: string;
  const ACaptions, AValues: TArray<string>): TComponent;
var
  mBox: TAtlasChoiceBox;
begin
  mBox := TAtlasChoiceBox.Create(FForm);
  mBox.Parent := NewRow(cRowHeight);
  mBox.SetChoices(ACaptions);
  Result := mBox;
end;

function TFakeSettingsSectionHost.AddKey(const AKey, ACaption: string): TComponent;
begin
  Result := AddText(AKey, ACaption);
end;

function TFakeSettingsSectionHost.AddOwnCheck(const ACaption: string; const AKeys: TArray<string>): TComponent;
begin
  Result := AddSwitch('', ACaption);
end;

function TFakeSettingsSectionHost.AddOwnNumber(const ACaption: string; const AKeys: TArray<string>): TComponent;
begin
  Result := AddText('', ACaption);
end;

function TFakeSettingsSectionHost.AddOwnText(const ACaption: string; const AKeys: TArray<string>): TComponent;
begin
  Result := AddText('', ACaption);
end;

function TFakeSettingsSectionHost.AddOwnChoice(const ACaption: string;
  const ACaptions, AKeys: TArray<string>): TComponent;
begin
  Result := AddChoice('', ACaption, ACaptions, ACaptions);
end;

procedure TFakeSettingsSectionHost.ShareKeys(AControl: TComponent; const AKeys: TArray<string>);
begin
  // Ohne Punkte und Zurücksetzen.
end;

function TFakeSettingsSectionHost.AddRow(AHeight: Integer; const AKeys: TArray<string>): TComponent;
begin
  Result := NewRow(AHeight);
end;

procedure TFakeSettingsSectionHost.Attach(ARow, AAnchor: TComponent);
begin
  // Ohne Unterpunkte und Rahmen.
end;

procedure TFakeSettingsSectionHost.Changed;
begin
  Inc(FChanges);
end;

procedure TFakeSettingsSectionHost.Allow(AControl: TComponent; AEnabled: Boolean);
begin
  (AControl as TControl).Enabled := AEnabled;
end;

function TFakeSettingsSectionHost.ListReady(AControl: TComponent): Boolean;
begin
  Result := FReady;
  if Result then
  begin
    (AControl as TWinControl).HandleNeeded;
  end;
end;

function TFakeSettingsSectionHost.Reveal(const AKey: string): Boolean;
begin
  Result := False;
end;

function TFakeSettingsSectionHost.Shows(const AKey: string): Boolean;
begin
  Result := False;
end;

end.
