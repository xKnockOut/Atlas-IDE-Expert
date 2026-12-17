/// <summary>Abgleich der Code Lenses (TAtlasLensPoll) mit der laufenden Sitzung: Der Abruf in Atlas.ToolsApi kennt
/// keine Sitzung und bekommt den Abgleich als Rückruf. Server indexiert (#874) oder Fehler beim Abgleich: beschäftigt,
/// später noch einmal. Nur im Hauptthread (die Sitzung führt ihre Dokumentstände nicht threadsicher).</summary>
unit Atlas.ToolsApi.EditorLines.LensSession;

interface

uses
  Atlas.Plugin.Lsp.Session,
  Atlas.ToolsApi.EditorLines.Lens;

type
  TAtlasLensSessions = class
  public
    /// <summary>Abgleich über ASession; nil ohne Sitzung (dann fragt der Abruf nicht).</summary>
    class function SyncOf(ASession: TLspSession): TAtlasLensSync; static;
  end;

implementation

uses
  Atlas.Plugin.Lsp.Client;

/// <summary>Abgleich über ASession (nicht nil).</summary>
function SessionSync(ASession: TLspSession): TAtlasLensSync;
begin
  Result :=
    function(const AFileName, AText: string): TAtlasLensSyncResult
    var
      mPercent: Integer;
    begin
      Result := TAtlasLensSyncResult.Busy;
      if ASession.Indexing(mPercent) then
      begin
        Exit;
      end;
      try
        ASession.Sync(AFileName, AText);
      except
        on ELspClientError do
        begin
          // Server weg oder beschäftigt.
          Exit;
        end;
      end;
      Result := TAtlasLensSyncResult.Synced;
    end;
end;

{ TAtlasLensSessions }

class function TAtlasLensSessions.SyncOf(ASession: TLspSession): TAtlasLensSync;
begin
  Result := nil;
  if ASession <> nil then
  begin
    Result := SessionSync(ASession);
  end;
end;

end.
