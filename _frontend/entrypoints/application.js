import "~/prism";

import { Application } from "@hotwired/stimulus";
import ScrollTo from "stimulus-scroll-to";
import ScrollProgress from "stimulus-scroll-progress";
import TextareaAutogrow from "stimulus-textarea-autogrow";

const application = Application.start();

application.register("scroll-to", ScrollTo);
application.register("scroll-progress", ScrollProgress);
application.register("textarea-autogrow", TextareaAutogrow);
