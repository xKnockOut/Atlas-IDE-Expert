/// <summary>Suchtreffer in Formulardateien im Designer zeigen (#2291).</summary>
/// <remarks>Die Suche meldet über IAtlasFormLocate (Atlas.IDE.Base.Foundation.FormLocate, Adapter
/// Atlas.IDE.Designer.Adapters.FormLocate) Datei, Komponente und Eigenschaft eines Treffers in einer .dfm/.fmx.
/// - Öffnet die Unit neben der Formulardatei (.pas, sonst .cpp) und wechselt auf das Register „Design“.
/// - Sucht die Komponente Glied für Glied (pnlKopf.btnSpeichern, fraAdresse.edtOrt): Eingebettete Frames besitzen
///   ihre Komponenten selbst; aktiviert Registerseiten auf dem Weg und wählt sie aus (TAtlasDesignerAccess.Show).
/// - Den Objektinspektor auf eine Eigenschaft stellen kann die Open Tools API nicht: Die Eigenschaft steht in der
///   Meldungszeile.
/// - False ohne Unit, Formular oder Komponente: Die Suche zeigt die Zeile dann als Text.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.FormHits;

interface

uses
  System.SysUtils,
  System.Classes;

type
  TAtlasIdeFormHits = class
  public
    /// <summary>Unit zur Formulardatei AFormFile; leer ohne.</summary>
    class function UnitOf(const AFormFile: string): string; static;
    /// <summary>Komponente zum Pfad AComponentPath unter ARoot (leer: ARoot); nil ohne sie.</summary>
    class function ComponentAt(ARoot: TComponent; const AComponentPath: string): TComponent; static;
    /// <summary>Öffnet das Formular AFormFile, markiert die Komponente AComponentPath und zeigt APropertyPath als
    /// Zeile an AOnMessage (Meldungsansicht); False, wenn das nicht geht.</summary>
    class function Show(const AFormFile, AComponentPath, APropertyPath: string;
      const AOnMessage: TProc<string>): Boolean; static;
  end;

implementation

uses
  ToolsAPI,
  Atlas.Plugin.Calls.Optional,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.ToolsApi.Designer.View,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Designer.Forms.Hosting.Access,
  Atlas.IDE.Designer.Forms.Hosting.Reveal,
  Atlas.IDE.Designer.Forms.Hosting.Texts;

{ TAtlasIdeFormHits }

class function TAtlasIdeFormHits.UnitOf(const AFormFile: string): string;
begin
  Result := ChangeFileExt(AFormFile, '.pas');
  if FileExists(Result) then
  begin
    Exit;
  end;
  Result := ChangeFileExt(AFormFile, '.cpp');
  if not FileExists(Result) then
  begin
    Result := '';
  end;
end;

class function TAtlasIdeFormHits.ComponentAt(ARoot: TComponent; const AComponentPath: string): TComponent;
var
  mOwner: TComponent;
  mName: string;
begin
  Result := ARoot;
  if (ARoot = nil) or (AComponentPath = '') then
  begin
    Exit;
  end;
  mOwner := ARoot;
  for mName in AComponentPath.Split(['.']) do
  begin
    Result := TAtlasDesignerReveal.FindComponent(mOwner, mName);
    if Result = nil then
    begin
      Exit;
    end;
    // Glieder unter einem eingebetteten Frame gehören dem Frame.
    if csInline in Result.ComponentState then
    begin
      mOwner := Result;
    end;
  end;
end;

class function TAtlasIdeFormHits.Show(const AFormFile, AComponentPath, APropertyPath: string;
  const AOnMessage: TProc<string>): Boolean;
var
  mText: string;
  mUnit: string;
  mEditor: IOTAFormEditor;
  mComponent: TComponent;
begin
  Result := False;
  mUnit := UnitOf(AFormFile);
  if (mUnit = '') or not TAtlasIdeNavigation.ShowFile(mUnit) then
  begin
    Exit;
  end;
  mEditor := TAtlasDesignerAccess.FormEditorOf(mUnit);
  if mEditor = nil then
  begin
    Exit;
  end;
  // Register „Design“ zuerst: Das Formular entsteht erst dabei.
  mEditor.Show;
  mComponent := ComponentAt(TAtlasIdeDesignerView.RootOf(mEditor), AComponentPath);
  Result := TAtlasDesignerAccess.Show(mEditor, mComponent);
  if Result and (APropertyPath <> '') then
  begin
    mText := TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerFormHitProperty,
      [mComponent.Name, APropertyPath]);
    TAtlasGuard.Log('Im Designer zeigen: ' + mText);
    TAtlasCalls.Send(AOnMessage, mText);
  end;
end;

end.
