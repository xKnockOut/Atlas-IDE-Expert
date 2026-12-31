/// <summary>Kontextmenü der Aktivitätsleisten, je Aufruf neu gefüllt; ein Klick reicht die Aktion des Eintrags
/// weiter.</summary>
/// <remarks>
/// Aktivitätsleisten (#3055), Kontextmenü: ein Aufklappmenü, das je Aufruf neu gefüllt wird. Jeder Eintrag trägt
/// eine Aktion; ein Klick reicht sie an ARun weiter (die Leisten führen sie nach dem Schließen des Menüs aus).
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Base.ActivityBar.Hosting.Menu;

interface

uses
  System.SysUtils,
  System.Types,
  Vcl.Menus;

type
  TAtlasActivityMenu = class
  private
    FMenu: TPopupMenu;
    FActions: TArray<TProc>;
    FRun: TProc<TProc>;
    /// <summary>Klick auf einen Menüeintrag: reicht dessen Aktion (Index im Tag) an ARun weiter.</summary>
    procedure Clicked(Sender: TObject);
  public
    /// <summary>ARun führt die Aktion eines gewählten Eintrags aus.</summary>
    constructor Create(const ARun: TProc<TProc>);
    destructor Destroy; override;
    /// <summary>Leert das Menü für den nächsten Aufruf.</summary>
    procedure Start;
    /// <summary>Eintrag unter AParent (nil = oberste Ebene).</summary>
    procedure Add(AParent: TMenuItem; const ACaption: string; const AAction: TProc);
    /// <summary>Eintrag mit Zustand: gesperrt bzw. mit Häkchen.</summary>
    procedure AddState(AParent: TMenuItem; const ACaption: string; const AAction: TProc; AEnabled, AChecked: Boolean);
    /// <summary>Fügt eine Trennlinie an.</summary>
    procedure AddLine;
    /// <summary>Untermenü auf oberster Ebene.</summary>
    function AddSub(const ACaption: string): TMenuItem;
    /// <summary>Aufklappen an APoint (Bildschirm).</summary>
    procedure Popup(const APoint: TPoint);
    /// <summary>Das Aufklappmenü.</summary>
    property Menu: TPopupMenu read FMenu;
  end;

implementation

uses
  Atlas.Vcl.Controls.Menus;

const
  cLineCaption = '-';
  cNoAction = -1;

constructor TAtlasActivityMenu.Create(const ARun: TProc<TProc>);
begin
  inherited Create;
  FRun := ARun;
  FMenu := TPopupMenu.Create(nil);
end;

destructor TAtlasActivityMenu.Destroy;
begin
  FActions := nil;
  FMenu.Free;
  inherited Destroy;
end;

procedure TAtlasActivityMenu.Start;
begin
  FMenu.Items.Clear;
  FActions := nil;
end;

procedure TAtlasActivityMenu.Add(AParent: TMenuItem; const ACaption: string; const AAction: TProc);
begin
  AddState(AParent, ACaption, AAction, True, False);
end;

procedure TAtlasActivityMenu.AddState(AParent: TMenuItem; const ACaption: string; const AAction: TProc; AEnabled,
  AChecked: Boolean);
var
  mItem: TMenuItem;
begin
  SetLength(FActions, Length(FActions) + 1);
  FActions[High(FActions)] := AAction;
  if AParent = nil then
  begin
    AParent := FMenu.Items;
  end;
  mItem := TAtlasMenus.Add(FMenu, AParent, ACaption, High(FActions), Clicked);
  mItem.Enabled := AEnabled;
  mItem.Checked := AChecked;
end;

procedure TAtlasActivityMenu.AddLine;
begin
  TAtlasMenus.Add(FMenu, FMenu.Items, cLineCaption, cNoAction, nil);
end;

function TAtlasActivityMenu.AddSub(const ACaption: string): TMenuItem;
begin
  Result := TAtlasMenus.Add(FMenu, FMenu.Items, ACaption, cNoAction, nil);
end;

procedure TAtlasActivityMenu.Popup(const APoint: TPoint);
begin
  FMenu.Popup(APoint.X, APoint.Y);
end;

procedure TAtlasActivityMenu.Clicked(Sender: TObject);
var
  mIndex: Integer;
begin
  mIndex := (Sender as TMenuItem).Tag;
  if (mIndex >= 0) and (mIndex <= High(FActions)) and Assigned(FActions[mIndex]) and Assigned(FRun) then
  begin
    FRun(FActions[mIndex]);
  end;
end;

end.
