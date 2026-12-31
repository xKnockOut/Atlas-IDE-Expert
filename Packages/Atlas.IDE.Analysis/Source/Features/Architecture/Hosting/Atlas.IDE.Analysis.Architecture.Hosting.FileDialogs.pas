/// <summary>Dateidialoge des Fensters „Atlas-Architektur“: Ziel zum Speichern und Stand zum Vergleichen
/// wählen.</summary>
/// <remarks>
/// Dateidialoge des Fensters „Atlas-Architektur“: Ziel zum Speichern (HTML-Bericht, Stand als JSON) und Stand zum
/// Vergleichen öffnen.</remarks>
unit Atlas.IDE.Analysis.Architecture.Hosting.FileDialogs;

interface

uses
  Atlas.IDE.Analysis.Architecture.Hosting.Texts;

type
  TAtlasArchFileDialogs = record
  public
    /// <summary>Speicherdialog mit Filter AFilter und Endung AExtension; Vorschlag „Architektur-ATitle“. True mit
    /// gewählter Datei.</summary>
    class function ChooseTarget(AFilter: TAtlasArchitectureTextId; const AExtension, ATitle: string;
      out AFileName: string): Boolean; static;
    /// <summary>Öffnen-Dialog für einen gespeicherten Stand, vorgewählt ACurrent; True mit gewählter Datei.</summary>
    class function ChooseBaseline(const ACurrent: string; out AFileName: string): Boolean; static;
  end;

implementation

uses
  Vcl.Dialogs;

{ TAtlasArchFileDialogs }

class function TAtlasArchFileDialogs.ChooseTarget(AFilter: TAtlasArchitectureTextId; const AExtension,
  ATitle: string; out AFileName: string): Boolean;
var
  mDialog: TSaveDialog;
begin
  mDialog := TSaveDialog.Create(nil);
  try
    mDialog.Filter := TAtlasArchitectureStrings.Text(AFilter);
    mDialog.DefaultExt := AExtension;
    mDialog.Options := mDialog.Options + [ofOverwritePrompt, ofPathMustExist];
    if ATitle <> '' then
    begin
      mDialog.FileName := 'Architektur-' + ATitle + '.' + AExtension;
    end;
    Result := mDialog.Execute;
    AFileName := mDialog.FileName;
  finally
    mDialog.Free;
  end;
end;

class function TAtlasArchFileDialogs.ChooseBaseline(const ACurrent: string; out AFileName: string): Boolean;
var
  mDialog: TOpenDialog;
begin
  mDialog := TOpenDialog.Create(nil);
  try
    mDialog.Filter := TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.ArchitectureStateFilter);
    mDialog.DefaultExt := 'json';
    mDialog.Options := mDialog.Options + [ofFileMustExist, ofPathMustExist];
    if ACurrent <> '' then
    begin
      mDialog.FileName := ACurrent;
    end;
    Result := mDialog.Execute;
    AFileName := mDialog.FileName;
  finally
    mDialog.Free;
  end;
end;

end.
