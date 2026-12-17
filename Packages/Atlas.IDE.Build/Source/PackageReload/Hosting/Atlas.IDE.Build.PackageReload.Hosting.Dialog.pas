/// <summary>Rückfrage „Package austauschen“ (VCL, im Code gebaut): Formulare schließen und Package austauschen oder
/// ohne Austausch bauen.</summary>
/// <remarks>
/// Rückfrage „Package austauschen“ (#534), reine VCL, im Code gebaut: Offene Formulare nutzen Komponenten aus dem
/// Package, das gebaut wird. Der Benutzer entscheidet, ob Atlas die Formulare schließt und das Package austauscht
/// oder ohne Austausch gebaut wird. Atlas schließt nichts ohne diese Antwort.</remarks>
unit Atlas.IDE.Build.PackageReload.Hosting.Dialog;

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
    /// <summary>Baut die Rückfrage für das Package APackage und die offenen Formulare AForms.</summary>
    constructor CreateDialog(AOwner: TComponent; const APackage: string; const AForms: TArray<string>);
    /// <summary>Frage modal stellen; True = Formulare schließen und austauschen.</summary>
    class function Ask(const APackage: string; const AForms: TArray<string>): Boolean; static;
    /// <summary>Erklärung mit Package und Formularen.</summary>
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
  mForms: TArray<string>;
  mIndex: Integer;
begin
  inherited CreateDialog(AOwner, TAtlasPackageReloadStrings.Text(TAtlasPackageReloadTextId.AskTitle), cDialogWidth);
  SetLength(mForms, Length(AForms));
  for mIndex := 0 to High(AForms) do
  begin
    mForms[mIndex] := ExtractFileName(AForms[mIndex]);
  end;
  FNote := AddNote(cNoteHeight);
  FNote.ShowAccelChar := False;
  FNote.ShowNote(TAtlasPackageReloadStrings.Fmt(TAtlasPackageReloadTextId.AskText,
    [APackage, string.Join(', ', mForms)]), TAtlasSignalKind.Warn);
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
