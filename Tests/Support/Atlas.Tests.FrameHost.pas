/// <summary>Formular mit einem Frame für Tests der Werkzeugfenster.</summary>
/// <remarks>
/// Wirt eines Frames im Test: Sprache Deutsch, ein Formular von 600 × 500 und der Frame mit Fenster, füllend darin.
/// Die Freigabe räumt beides ab und stellt die Sprache wieder her. Nur unter Delphi (VCL).</remarks>
unit Atlas.Tests.FrameHost;

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Atlas.Plugin.Localization.Strings;

type
  TAtlasFrameHost = class
  private
    FForm: TForm;
    FFrame: TCustomFrame;
    FLanguage: TAtlasLanguage;
  public
    /// <summary>Legt das Formular mit einem Frame der Klasse AFrameClass an.</summary>
    constructor Create(AFrameClass: TCustomFrameClass);
    /// <summary>Gibt Formular und Frame frei und stellt die Sprache wieder her.</summary>
    destructor Destroy; override;
    /// <summary>Drückt AKey mit AShift in AControl.</summary>
    class procedure Press(AControl: TWinControl; AKey: Word; AShift: TShiftState); static;
    /// <summary>Der Frame; gehört dem Formular.</summary>
    property Frame: TCustomFrame read FFrame;
  end;

implementation

const
  cWidth = 600;
  cHeight = 500;

type
  /// <summary>Zugriff auf die geschützten Tastenereignisse.</summary>
  TWinControlAccess = class(TWinControl);

{ TAtlasFrameHost }

constructor TAtlasFrameHost.Create(AFrameClass: TCustomFrameClass);
begin
  inherited Create;
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FForm := TForm.CreateNew(nil);
  FForm.Width := cWidth;
  FForm.Height := cHeight;
  FFrame := AFrameClass.Create(FForm);
  FFrame.Parent := FForm;
  FFrame.Align := alClient;
  FForm.HandleNeeded;
  FFrame.HandleNeeded;
end;

destructor TAtlasFrameHost.Destroy;
begin
  FForm.Free;
  TAtlasStrings.Language := FLanguage;
  inherited Destroy;
end;

class procedure TAtlasFrameHost.Press(AControl: TWinControl; AKey: Word; AShift: TShiftState);
var
  mKey: Word;
begin
  mKey := AKey;
  TWinControlAccess(AControl).KeyDown(mKey, AShift);
end;

end.
