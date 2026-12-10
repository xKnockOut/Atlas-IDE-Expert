unit Atlas.IDE.Build.PackageReload.Hosting.Dialog;

// Rückfrage „Package austauschen“ (#534), reine VCL, im Code gebaut: Offene Formulare nutzen Komponenten aus dem Package,
// das gebaut wird. Der Benutzer entscheidet, ob Atlas die Formulare schließt und das Package austauscht oder ohne
// Austausch gebaut wird. Atlas schließt nichts ohne diese Antwort.

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Atlas.Vcl.Forms.Dialog;

type
  TAtlasPackageReloadDialog = class(TAtlasDialog)
  private
    FNote: TAtlasNoteLabel;
  public
    constructor CreateDialog(AOwner: TComponent; const APackage: string; const AForms: TArray<string>);
    /// <summary>Frage modal stellen; True = Formulare schließen und austauschen.</summary>
    class function Ask(const APackage: string; const AForms: TArray<string>): Boolean; static;
    property Note: TAtlasNoteLabel read FNote;
  end;

implementation

uses
  Atlas.Plugin.Style.Signal,
  Atlas.IDE.Build.PackageReload.Hosting.Texts;

const
  // Logische Pixel bei 96 dpi.
  cDialogWidth = 520;
  cNoteHeight = 60;

{ TAtlasPackageReloadDialog }

constructor TAtlasPackageReloadDialog.CreateDialog(AOwner: TComponent; const APackage: string;
  const AForms: TArray<string>);
var
  mButtons: TAtlasButtonRow;
  mForms: string;
  mForm: string;
begin
  inherited CreateDialog(AOwner, TAtlasPackageReloadStrings.Text(TAtlasPackageReloadTextId.AskTitle), cDialogWidth);
  mForms := '';
  for mForm in AForms do
  begin
    if mForms <> '' then
    begin
      mForms := mForms + ', ';
    end;
    mForms := mForms + ExtractFileName(mForm);
  end;
  FNote := AddNote(cNoteHeight);
  FNote.ShowAccelChar := False;
  FNote.ShowNote(TAtlasPackageReloadStrings.Fmt(TAtlasPackageReloadTextId.AskText, [APackage, mForms]),
    TAtlasSignalKind.Warn);
  mButtons := AddButtonRow;
  mButtons.AddButton(TAtlasPackageReloadStrings.Text(TAtlasPackageReloadTextId.AskClose),
    TAtlasButtonKind.Default).ModalResult := mrOk;
  mButtons.AddButton(TAtlasPackageReloadStrings.Text(TAtlasPackageReloadTextId.AskKeep), TAtlasButtonKind.Cancel);
  FitHeight;
end;

class function TAtlasPackageReloadDialog.Ask(const APackage: string; const AForms: TArray<string>): Boolean;
var
  mDialog: TAtlasPackageReloadDialog;
begin
  mDialog := TAtlasPackageReloadDialog.CreateDialog(nil, APackage, AForms);
  try
    Result := mDialog.ShowModal = mrOk;
  finally
    mDialog.Free;
  end;
end;

end.
