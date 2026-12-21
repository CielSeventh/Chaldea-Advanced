// Remember to set a package in order for home_widget to find the Receiver
package com.cielseventh.chaldeaadvanced

import es.antonborri.home_widget.HomeWidgetGlanceWidgetReceiver

class FakerStatusWidgetReceiver : HomeWidgetGlanceWidgetReceiver<FakerStatusWidget>() {
    override val glanceAppWidget = FakerStatusWidget()
}
