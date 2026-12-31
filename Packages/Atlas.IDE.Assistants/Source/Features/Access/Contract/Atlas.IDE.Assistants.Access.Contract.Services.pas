/// <summary>Dienste der IDE für die Eingänge, das KI-Protokoll und die Kopplung als Record mit
/// Methodenreferenzen.</summary>
/// <remarks>
/// Dienste der IDE für die Eingänge, das KI-Protokoll und die Kopplung der KI-Assistenten (#3093): Die Shell füllt
/// den Record mit Methodenreferenzen auf Base (Meldungsansicht, Statusfeld, Editorpuffer, Änderungen, Projekte) und
/// gibt ihn den Teilen beim Erzeugen mit; die Teile leben nicht länger als das Modul. So kennt das Feature von
/// Base nur Foundation, und die Abläufe bleiben ohne IDE testbar.</remarks>
unit Atlas.IDE.Assistants.Access.Contract.Services;

interface

uses
  System.SysUtils,
  System.Types,
  Atlas.Plugin.Build.Contract.Requests,
  Atlas.Plugin.Files.Contract,
  Atlas.Plugin.Lsp.Contract.WorkspaceEdits,
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.Status.Contract;

type
  /// <summary>AEdit im Editor anwenden (nicht offene Dateien nach APolicy) mit AUndoName für „Rückgängig“; liefert
  /// den Fehler, '' bei Erfolg.</summary>
  TAtlasAccessApplyEdit = reference to function(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
    const AUndoName: string): string;

  /// <summary>AProject öffnen, falls es nicht offen ist (mit AGroup die ganze Projektgruppe), und zum aktiven
  /// Projekt machen.</summary>
  TAtlasAccessOpenProject = reference to procedure(const AProject, AGroup: string);

  /// <summary>AProject nur für einen Build öffnen, ohne das aktive Projekt zu wechseln (#3932). Liefert die
  /// Prozedur, die es danach schließt und das vorher aktive Projekt zurückstellt; nil, wenn es schon offen
  /// war.</summary>
  TAtlasAccessOpenTemporary = reference to function(const AProject: string): TProc;

  /// <summary>Statusfeld setzen; ein leerer Text entfernt es.</summary>
  TAtlasAccessStatusItem = reference to procedure(const AExtra: TAtlasStatusExtra);

  TAtlasAccessServices = record
    /// <summary>Zeile für die Meldungsansicht.</summary>
    Message: TProc<string>;
    /// <summary>Warnung für die Meldungsansicht.</summary>
    Warning: TProc<string>;
    StatusItem: TAtlasAccessStatusItem;
    /// <summary>Offene Dateien der IDE.</summary>
    Files: IAtlasEditorFiles;
    ApplyEdit: TAtlasAccessApplyEdit;
    OpenProject: TAtlasAccessOpenProject;
    /// <summary>Projekt nur für einen Build öffnen.</summary>
    OpenTemporary: TAtlasAccessOpenTemporary;
    /// <summary>Fläche für Hinweise: das Hauptfenster der IDE, sonst der Arbeitsbereich des Bildschirms.</summary>
    NoticeArea: TFunc<TRect>;
    /// <summary>Statusfeld AId entfernen.</summary>
    procedure ClearStatus(const AId: string);
    /// <summary>AText in die Meldungsansicht, wenn Message gesetzt ist.</summary>
    procedure Say(const AText: string);
    /// <summary>Projekt des Auftrags ARequest öffnen, bei Temporary nur für den Build. Liefert, was nach dem Build
    /// zu tun ist; nil, wenn nichts.</summary>
    function OpenForBuild(const ARequest: TAtlasBuildRequest): TProc;
  end;

implementation

{ TAtlasAccessServices }

procedure TAtlasAccessServices.ClearStatus(const AId: string);
begin
  if Assigned(StatusItem) then
  begin
    StatusItem(TAtlasStatusExtra.Make(AId, '', '', nil));
  end;
end;

procedure TAtlasAccessServices.Say(const AText: string);
begin
  if Assigned(Message) then
  begin
    Message(AText);
  end;
end;

function TAtlasAccessServices.OpenForBuild(const ARequest: TAtlasBuildRequest): TProc;
begin
  Result := nil;
  if ARequest.Temporary and Assigned(OpenTemporary) then
  begin
    Result := OpenTemporary(ARequest.Project);
  end
  else if Assigned(OpenProject) then
  begin
    OpenProject(ARequest.Project, ARequest.Group);
  end;
end;

end.
