unit Atlas.IDE.Tracker.Issues.Hosting.Attach.Sources;

// Quellen des Dialogs „An Issue anhängen …“ (#1276), die aus der IDE kommen:
// - das Bild des Formulars bzw. Frames im Designer des aktiven Moduls
//   (GetFormImage bzw. PaintTo; nil bei Datenmodul, FMX oder ohne Designer),
// - aus dem Bericht des Debuggers (#1455, von der Shell aus der Registry der Module): der
//   debuggte Prozess, das gestartete Projekt, die Debug-Notiz (#582) und der
//   Exception-Verlauf (#517).
// Ohne Modul, das eine Debug-Sitzung kennt, liefern die Abfragen leere Werte.

interface

uses
  Vcl.Graphics,
  Atlas.IDE.Base.Foundation.DebugReport;

type
  TAtlasIdeAttachSources = record
  public const
    /// <summary>Höchstens so viele Einträge des Exception-Verlaufs.</summary>
    cMaxExceptions = 20;
  public
    /// <summary>Bild des Formulars bzw. Frames im Designer des aktiven Moduls mit seinem Namen; nil ohne. Der
    /// Aufrufer gibt das Bild frei.</summary>
    class function DesignerImage(out AName: string): TBitmap; static;
    /// <summary>Kennung des debuggten Prozesses; 0 ohne.</summary>
    class function ProcessId(const AReport: IAtlasDebugReportSource): Cardinal; static;
    /// <summary>Beim Debuggen das gestartete Projekt; '' ohne.</summary>
    class function LaunchProject(const AReport: IAtlasDebugReportSource): string; static;
    /// <summary>Debug-Notiz des aktuellen Halts mit Dateiname; False, wenn das Programm nicht angehalten ist oder
    /// kein Modul eine Debug-Sitzung kennt.</summary>
    class function DebugNote(const AReport: IAtlasDebugReportSource;
      out AMarkdown, AFileName: string): Boolean; static;
    /// <summary>Exception-Verlauf der Sitzung als Text, neueste zuerst; '' ohne Einträge.</summary>
    class function ExceptionsText(const AReport: IAtlasDebugReportSource;
      out ACount: Integer): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  ToolsAPI;

/// <summary>Bild eines Formulars bzw. Frames im Designer; nil ohne Fenster.</summary>
function RootImage(ARoot: TComponent): TBitmap;
begin
  Result := nil;
  if ARoot is TCustomForm then
  begin
    Result := TCustomForm(ARoot).GetFormImage;
  end
  else if (ARoot is TWinControl) and TWinControl(ARoot).HandleAllocated then
  begin
    Result := TBitmap.Create;
    try
      Result.SetSize(TWinControl(ARoot).Width, TWinControl(ARoot).Height);
      TWinControl(ARoot).PaintTo(Result.Canvas.Handle, 0, 0);
    except
      FreeAndNil(Result);
      raise;
    end;
  end;
end;

/// <summary>Wurzel des ersten Formular-Editors im Modul; nil ohne.</summary>
function DesignerRoot(const AModule: IOTAModule): TComponent;
var
  mEditor: IOTAFormEditor;
  mComponent: INTAComponent;
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to AModule.ModuleFileCount - 1 do
  begin
    if Supports(AModule.ModuleFileEditors[mIndex], IOTAFormEditor, mEditor) and
      Supports(mEditor.GetRootComponent, INTAComponent, mComponent) then
    begin
      Exit(mComponent.GetComponent);
    end;
  end;
end;

{ TAtlasIdeAttachSources }

class function TAtlasIdeAttachSources.DesignerImage(out AName: string): TBitmap;
var
  mServices: IOTAModuleServices;
  mRoot: TComponent;
begin
  Result := nil;
  AName := '';
  mRoot := nil;
  if Supports(BorlandIDEServices, IOTAModuleServices, mServices) and (mServices.CurrentModule <> nil) then
  begin
    mRoot := DesignerRoot(mServices.CurrentModule);
  end;
  if mRoot <> nil then
  begin
    Result := RootImage(mRoot);
  end;
  if Result <> nil then
  begin
    AName := mRoot.Name;
  end;
end;

class function TAtlasIdeAttachSources.ProcessId(const AReport: IAtlasDebugReportSource): Cardinal;
begin
  Result := 0;
  if AReport <> nil then
  begin
    Result := AReport.DebuggedProcessId;
  end;
end;

class function TAtlasIdeAttachSources.LaunchProject(const AReport: IAtlasDebugReportSource): string;
begin
  Result := '';
  if AReport <> nil then
  begin
    Result := AReport.LaunchProject;
  end;
end;

class function TAtlasIdeAttachSources.DebugNote(const AReport: IAtlasDebugReportSource;
  out AMarkdown, AFileName: string): Boolean;
begin
  AMarkdown := '';
  AFileName := '';
  Result := (AReport <> nil) and AReport.DebugNote(AMarkdown, AFileName);
end;

class function TAtlasIdeAttachSources.ExceptionsText(const AReport: IAtlasDebugReportSource;
  out ACount: Integer): string;
begin
  Result := '';
  ACount := 0;
  if AReport <> nil then
  begin
    Result := AReport.ExceptionsText(cMaxExceptions, ACount);
  end;
end;

end.
