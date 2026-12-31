/// <summary>Änderungen am Code für die Editor-Funktionen über IAtlasCodeEdits aus Base.</summary>
/// <remarks>
/// Änderungen am Code für die Editor-Funktionen (#2929): übernimmt über IAtlasCodeEdits, das Base bereitstellt;
/// Atlas.IDE.Editor.Shell.Composition.Start setzt die Quelle beim Start (Use) und nimmt sie beim Abbau zurück.
/// Ohne Quelle ändert Apply nichts und meldet das als Fehler, CurrentText liefert '', Confirm False.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Adapters.CodeEdits;

interface

uses
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.IDE.Base.Foundation.CodeEdits;

type
  TAtlasCodeEdits = class
  public const
    /// <summary>Fehler von Apply ohne Quelle (Abbau läuft).</summary>
    cNotAvailable = 'not available';
  private class var
    FSource: IAtlasCodeEdits;
  public
    /// <summary>Quelle setzen (nil: zurücknehmen).</summary>
    class procedure Use(const ASource: IAtlasCodeEdits); static;
    /// <summary>Wendet AEdit an. APolicy: nicht geöffnete Dateien im Editor öffnen oder auf die Platte schreiben.
    /// AAction: Name der Aktion im Änderungsprotokoll (#721).</summary>
    class function Apply(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
      const AAction: string): TAtlasWorkspaceEditResult; static;
    /// <summary>Aktueller Text: offener Puffer, offenes Formular, sonst die Datei auf der Platte; '' wenn sie fehlt.
    /// </summary>
    class function CurrentText(const AFileName: string): string; static;
    /// <summary>Schickt der laufenden Sitzung den aktuellen Text aller offenen Dateien und Formulare (#402).
    /// </summary>
    class procedure SyncOpenBuffers; static;
    /// <summary>Vorschau von AEdit wie beim Umbenennen; True, wenn der Benutzer mit AApply übernimmt (leer: die
    /// übliche Beschriftung).</summary>
    class function Confirm(const ATitle, AHint, AApply: string; const AEdit: TLspWorkspaceEdit): Boolean; static;
    /// <summary>Stellvertreter für die Features: reicht jeden Aufruf an die jeweils gesetzte Quelle weiter (ohne
    /// Quelle wie hier: Apply meldet cNotAvailable).</summary>
    class function Proxy: IAtlasCodeEdits; static;
    /// <summary>Wendet AEdit an, nicht geöffnete Dateien auf die Platte; Fehler oder '' (Erzeugen-Menü, #719).
    /// </summary>
    class function ApplyToDisk(const AEdit: TLspWorkspaceEdit; const AAction: string): string; static;
  end;

implementation

type
  TCodeEditsProxy = class(TInterfacedObject, IAtlasCodeEdits)
  public
    function Apply(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
      const AAction: string): TAtlasWorkspaceEditResult;
    function CurrentText(const AFileName: string): string;
    procedure SyncOpenBuffers;
    function Confirm(const ATitle, AHint, AApply: string; const AEdit: TLspWorkspaceEdit): Boolean;
  end;

{ TCodeEditsProxy }

function TCodeEditsProxy.Apply(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
  const AAction: string): TAtlasWorkspaceEditResult;
begin
  Result := TAtlasCodeEdits.Apply(AEdit, APolicy, AAction);
end;

function TCodeEditsProxy.CurrentText(const AFileName: string): string;
begin
  Result := TAtlasCodeEdits.CurrentText(AFileName);
end;

procedure TCodeEditsProxy.SyncOpenBuffers;
begin
  TAtlasCodeEdits.SyncOpenBuffers;
end;

function TCodeEditsProxy.Confirm(const ATitle, AHint, AApply: string; const AEdit: TLspWorkspaceEdit): Boolean;
begin
  Result := TAtlasCodeEdits.Confirm(ATitle, AHint, AApply, AEdit);
end;

{ TAtlasCodeEdits }

class function TAtlasCodeEdits.ApplyToDisk(const AEdit: TLspWorkspaceEdit; const AAction: string): string;
begin
  Result := Apply(AEdit, TAtlasUnopenedPolicy.WriteToDisk, AAction).Error;
end;

class function TAtlasCodeEdits.Proxy: IAtlasCodeEdits;
begin
  Result := TCodeEditsProxy.Create;
end;

class procedure TAtlasCodeEdits.Use(const ASource: IAtlasCodeEdits);
begin
  FSource := ASource;
end;

class function TAtlasCodeEdits.Apply(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
  const AAction: string): TAtlasWorkspaceEditResult;
begin
  if FSource = nil then
  begin
    Result := Default(TAtlasWorkspaceEditResult);
    Result.Error := cNotAvailable;
    Exit;
  end;
  Result := FSource.Apply(AEdit, APolicy, AAction);
end;

class function TAtlasCodeEdits.CurrentText(const AFileName: string): string;
begin
  Result := '';
  if FSource <> nil then
  begin
    Result := FSource.CurrentText(AFileName);
  end;
end;

class procedure TAtlasCodeEdits.SyncOpenBuffers;
begin
  if FSource <> nil then
  begin
    FSource.SyncOpenBuffers;
  end;
end;

class function TAtlasCodeEdits.Confirm(const ATitle, AHint, AApply: string; const AEdit: TLspWorkspaceEdit): Boolean;
begin
  Result := (FSource <> nil) and FSource.Confirm(ATitle, AHint, AApply, AEdit);
end;

end.
