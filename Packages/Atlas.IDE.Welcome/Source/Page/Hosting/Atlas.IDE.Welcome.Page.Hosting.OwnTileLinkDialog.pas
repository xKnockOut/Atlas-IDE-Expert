/// <summary>Dialog für einen Knopf einer Links-Kachel (VCL): Webadresse bzw. Atlas-Befehl und Beschriftung.</summary>
/// <remarks>
/// Eigene Kacheln der Willkommensseite (#3807), „Weblink …“ und „Ändern“ im Dialog „Kachel bearbeiten“. „OK“ ist nur
/// mit einer Webadresse (http, https) frei: Atlas startet über eine Kachel nie ein Programm. Bei einem Befehl lässt
/// sich nur die Beschriftung ändern.</remarks>
unit Atlas.IDE.Welcome.Page.Hosting.OwnTileLinkDialog;

interface

uses
  System.Classes,
  Vcl.StdCtrls,
  Atlas.Plugin.OwnTiles.Contract,
  Atlas.Vcl.Forms.Dialog;

type
  /// <summary>Fragt Ziel und Beschriftung eines Knopfs ab.</summary>
  TAtlasOwnTileLinkDialog = class(TAtlasDialog)
  private
    FLink: TAtlasOwnTileLink;
    FTarget: TEdit;
    FCaption: TEdit;
    FNote: TAtlasNoteLabel;
    FOk: TButton;
    /// <summary>Hinweis und „OK“ nach dem Stand der Felder.</summary>
    procedure UpdateState;
    /// <summary>Ein Feld hat sich geändert.</summary>
    procedure FieldChange(Sender: TObject);
    /// <summary>Lesezugriff von Link: Angaben der Felder ohne Leerraum am Rand.</summary>
    function GetLink: TAtlasOwnTileLink;
  public
    /// <summary>Dialog mit den Angaben von ALink; ACommand ist die Beschriftung des Befehls, '' bei einer
    /// Webadresse.</summary>
    constructor CreateFor(const ALink: TAtlasOwnTileLink; const ACommand: string);
    /// <summary>Modal zeigen; True mit den neuen Angaben in ALink nach „OK“.</summary>
    class function Execute(var ALink: TAtlasOwnTileLink; const ACommand: string): Boolean; static;
    /// <summary>Angaben der Felder.</summary>
    property Link: TAtlasOwnTileLink read GetLink;
    /// <summary>Feld „Adresse“ bzw. „Befehl“.</summary>
    property TargetEdit: TEdit read FTarget;
    /// <summary>Feld „Beschriftung“.</summary>
    property CaptionEdit: TEdit read FCaption;
    /// <summary>Knopf „OK“.</summary>
    property OkButton: TButton read FOk;
  end;

implementation

uses
  System.SysUtils,
  System.UITypes,
  Vcl.ExtCtrls,
  Atlas.IDE.Welcome.Page.Hosting.OwnTilePages,
  Atlas.IDE.Welcome.Page.Hosting.OwnTileTexts,
  Atlas.Plugin.Style.Signal,
  Atlas.Text.WebAddress,
  Atlas.Vcl.Forms.Strings;

const
  cWidth = 480;
  cTargetWidth = 330;
  cCaptionWidth = 200;
  cNoteHeight = 20;

{ TAtlasOwnTileLinkDialog }

constructor TAtlasOwnTileLinkDialog.CreateFor(const ALink: TAtlasOwnTileLink; const ACommand: string);
var
  mTitle, mTarget: TAtlasOwnTileEditTextId;
  mButtons: TAtlasButtonRow;
begin
  mTitle := TAtlasOwnTileEditTextId.LinkUrlTitle;
  mTarget := TAtlasOwnTileEditTextId.LabelAddress;
  if ALink.Kind = TAtlasOwnTileLinkKind.Command then
  begin
    mTitle := TAtlasOwnTileEditTextId.LinkCommandTitle;
    mTarget := TAtlasOwnTileEditTextId.LabelCommand;
  end;
  inherited CreateDialog(nil, TAtlasOwnTileEditTexts.Text(mTitle), cWidth);
  FLink := ALink;
  FTarget := TAtlasOwnTileFields.Edit(Self, AddRow(TAtlasOwnTileFields.cRowHeight),
    TAtlasOwnTileEditTexts.Text(mTarget), cTargetWidth);
  FTarget.Text := ALink.Target;
  if ACommand <> '' then
  begin
    FTarget.Text := ACommand;
  end;
  FTarget.ReadOnly := ALink.Kind = TAtlasOwnTileLinkKind.Command;
  FCaption := TAtlasOwnTileFields.Edit(Self, AddRow(TAtlasOwnTileFields.cRowHeight),
    TAtlasOwnTileEditTexts.Text(TAtlasOwnTileEditTextId.LabelCaption), cCaptionWidth);
  FCaption.Text := ALink.Caption;
  FNote := AddNote(cNoteHeight);
  mButtons := AddButtonRow;
  mButtons.FlowStyle := fsRightLeftTopBottom;
  mButtons.AddButton(TAtlasFormsStrings.Text(TAtlasFormsTextId.Cancel), TAtlasButtonKind.Cancel);
  FOk := mButtons.AddButton(TAtlasFormsStrings.Text(TAtlasFormsTextId.Ok), TAtlasButtonKind.Default);
  FOk.ModalResult := mrOk;
  // Von rechts nach links angelegt, mit Tab von links nach rechts.
  FOk.TabOrder := 0;
  FitHeight;
  FTarget.OnChange := FieldChange;
  ActiveControl := FTarget;
  if FTarget.ReadOnly then
  begin
    ActiveControl := FCaption;
  end;
  UpdateState;
end;

class function TAtlasOwnTileLinkDialog.Execute(var ALink: TAtlasOwnTileLink; const ACommand: string): Boolean;
var
  mDialog: TAtlasOwnTileLinkDialog;
begin
  mDialog := TAtlasOwnTileLinkDialog.CreateFor(ALink, ACommand);
  try
    Result := mDialog.ShowModal = mrOk;
    if Result then
    begin
      ALink := mDialog.Link;
    end;
  finally
    mDialog.Free;
  end;
end;

function TAtlasOwnTileLinkDialog.GetLink: TAtlasOwnTileLink;
begin
  Result := FLink;
  Result.Caption := Trim(FCaption.Text);
  if FLink.Kind = TAtlasOwnTileLinkKind.Url then
  begin
    Result.Target := Trim(FTarget.Text);
  end;
end;

procedure TAtlasOwnTileLinkDialog.FieldChange(Sender: TObject);
begin
  UpdateState;
end;

procedure TAtlasOwnTileLinkDialog.UpdateState;
var
  mNote: string;
begin
  FOk.Enabled := (FLink.Kind = TAtlasOwnTileLinkKind.Command) or TWebAddress.IsValid(Trim(FTarget.Text));
  mNote := '';
  if not FOk.Enabled then
  begin
    mNote := TAtlasOwnTileEditTexts.Text(TAtlasOwnTileEditTextId.MissingAddress);
  end;
  FNote.ShowNote(mNote, TAtlasSignalKind.Info);
end;

end.
