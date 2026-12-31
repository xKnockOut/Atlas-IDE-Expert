/// <summary>Assistenten dieser Sitzung und Randmarken geänderter Zeilen.</summary>
/// <remarks>
/// Assistenten dieser Sitzung und Randmarken geänderter Zeilen (#2616), aus Atlas.IDE.Assistants.Shell.Composition
/// gelöst: Das Feature Access (IAtlasAccessParts) vergibt die Nummern, aus denen KI-Protokoll und Randmarken die Farbe
/// wählen; die Marken (IAtlasEditMarks) zeichnet die Schicht der Rinne TAtlasIdeEditMarks; TAtlasEditMarkSaves räumt
/// sie beim Speichern ab. Beide leben von der Anmeldung bis nach dem Abmelden des Moduls, wie das Protokoll.</remarks>
unit Atlas.IDE.Assistants.Shell.Marks;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.Text.AssistantOrigin.Contract,
  Atlas.IDE.Assistants.Access.Contract.EditMarks;

/// <summary>Randmarken AMarks übernehmen und ihre Schicht über AScope bereitstellen.</summary>
procedure StartMarks(const AScope: IAtlasModuleScope; const AMarks: IAtlasEditMarks);
/// <summary>Nach dem Abmelden: Marken loslassen.</summary>
procedure StopMarks;
/// <summary>Angewendete Änderung eines Assistenten (TAtlasEditedProc): Zeilen markieren, solange
/// assistants.editMarks an ist.</summary>
procedure MarksEdited(const AFileName: string; const AOrigin: TAtlasAssistantOrigin; const ABefore, AAfter: string;
  ASaved: Boolean);

implementation

uses
  System.SysUtils,
  Atlas.ToolsApi.Editor.Contract.GutterLayer,
  Atlas.ToolsApi.Editor.GutterMarks,
  Atlas.IDE.Assistants.Adapters.EditMarkSaves,
  Atlas.IDE.Assistants.Shell.EditMarks,
  Atlas.IDE.Assistants.Shell.Settings;

var
  GMarks: IAtlasEditMarks;

function CurrentMarks: IAtlasEditMarks;
begin
  Result := GMarks;
end;

procedure StartMarks(const AScope: IAtlasModuleScope; const AMarks: IAtlasEditMarks);
begin
  GMarks := AMarks;
  AScope.Provide(IAtlasGutterLayer, TAtlasIdeEditMarks.Create(CurrentMarks) as IAtlasGutterLayer);
  AScope.Provide(IAtlasFollowsSaves, TAtlasEditMarkSaves.Create(AMarks, TAtlasIdeGutterMarks.Invalidate) as
    IAtlasFollowsSaves);
end;

procedure StopMarks;
begin
  GMarks := nil;
end;

procedure MarksEdited(const AFileName: string; const AOrigin: TAtlasAssistantOrigin; const ABefore, AAfter: string;
  ASaved: Boolean);
begin
  if (GMarks = nil) or not TAtlasAssistantsShellSettings.Current.AssistantsEditMarks then
  begin
    Exit;
  end;
  GMarks.Edited(AFileName, AOrigin, ABefore, AAfter, ASaved, Now);
  TAtlasIdeGutterMarks.Invalidate;
end;

end.
